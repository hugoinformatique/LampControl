import AppKit
import Foundation

// Home Assistant, Elgato, Shelly and every device that is not a light.
extension AppState {

    // MARK: - Devices

    func devices(of kind: DeviceKind) -> [HomeDevice] {
        homeDevices.filter { device in
            device.kind == kind
                && (!hideOfflineLamps || device.online)
                && (searchText.isEmpty || device.name.localizedCaseInsensitiveContains(searchText))
        }
    }

    /// Without scenes and scripts, which are actions: used by the device counters.
    var countedDevices: [HomeDevice] { homeDevices.filter { $0.kind != .scene } }

    /// Kinds to offer as filters, in display order. Empty when there is only one.
    var availableDeviceKinds: [DeviceKind] {
        guard !homeDevices.isEmpty else { return [] }
        let present = Set(homeDevices.map(\.kind))
        let kinds = DeviceKind.allCases.filter { $0 == .light ? !lamps.isEmpty : present.contains($0) }
        return kinds.count > 1 ? kinds : []
    }

    func toggleDeviceDetails(_ device: HomeDevice) {
        if expandedDeviceIds.contains(device.id) {
            expandedDeviceIds.remove(device.id)
        } else {
            expandedDeviceIds.insert(device.id)
        }
    }

    @discardableResult
    func perform(_ command: DeviceCommand, on device: HomeDevice) async -> Bool {
        let expected = device.applying(command)
        updateDevice(expected)
        do {
            guard let provider = try makeLightProvider(for: device.providerID) as? any HomeProvider else {
                throw HomeDeviceError.unsupportedCommand
            }
            updateDevice(try await provider.perform(command, deviceId: device.nativeID))
            scheduleFollowUpSync(for: device)
            return true
        } catch {
            // Keep anything newer the device reported while we were waiting.
            if homeDevices.first(where: { $0.id == device.id }) == expected { updateDevice(device) }
            report(error)
            return false
        }
    }

    func updateDevice(_ next: HomeDevice) {
        guard let index = homeDevices.firstIndex(where: { $0.id == next.id }), homeDevices[index] != next else { return }
        homeDevices[index] = next
    }

    /// Covers keep moving after the command. Without a live connection, look again
    /// once they should have arrived.
    private func scheduleFollowUpSync(for device: HomeDevice) {
        let isLive = device.providerID == .homeAssistant && homeAssistantStatus == .live
        guard !isLive, device.kind == .cover || device.kind == .vacuum || device.providerID == .homeAssistant else { return }
        followUpSyncTask?.cancel()
        followUpSyncTask = Task { [weak self] in
            for seconds: UInt64 in [4, 20] {
                try? await Task.sleep(nanoseconds: seconds * 1_000_000_000)
                guard !Task.isCancelled else { return }
                await self?.refreshProvider(device.providerID)
            }
        }
    }

    private func refreshProvider(_ kind: LightProviderKind) async {
        guard let provider = try? makeLightProvider(for: kind) as? any HomeProvider,
              let snapshot = try? await provider.syncHome() else { return }
        replaceDevices(of: kind, with: stillWanted(snapshot))
    }

    /// Drops what was removed from the settings while the request was running.
    func stillWanted(_ snapshot: HomeSnapshot) -> HomeSnapshot {
        let configured = Set(configuredProviderKinds)
        let entities = Set(activeHomeAssistantEntityIDs)
        func isWanted(_ kind: LightProviderKind, _ nativeID: String) -> Bool {
            configured.contains(kind) && (kind != .homeAssistant || entities.contains(nativeID))
        }
        return HomeSnapshot(
            lamps: snapshot.lamps.filter { isWanted($0.providerID, $0.nativeID) },
            devices: snapshot.devices.filter { isWanted($0.providerID, $0.nativeID) }
        )
    }

    /// Home Assistant may announce an entity after the first sync: while it starts,
    /// some integrations are not loaded yet.
    func applyLive(_ update: HomeUpdate) {
        switch update {
        case .lamp(let lamp):
            guard let current = lamps.first(where: { $0.id == lamp.id }) else {
                return setDevices(lamps: lamps + [lamp], devices: homeDevices)
            }
            if current != lamp { updateLamp(lamp) }
        case .device(let device):
            guard homeDevices.contains(where: { $0.id == device.id }) else {
                return setDevices(lamps: lamps, devices: homeDevices + [device])
            }
            updateDevice(device)
        }
    }

    func replaceDevices(of kind: LightProviderKind, with snapshot: HomeSnapshot) {
        setDevices(
            lamps: lamps.filter { $0.providerID != kind } + snapshot.lamps,
            devices: homeDevices.filter { $0.providerID != kind } + snapshot.devices
        )
    }

    var homeDevicesHeight: CGFloat {
        var height: CGFloat = availableDeviceKinds.isEmpty ? 0 : 44
        let shown = homeDevices.filter { deviceFilter == nil || $0.kind == deviceFilter }
        height += CGFloat(Set(shown.map(\.kind)).count) * 36
        height += CGFloat(shown.count) * 60
        height += CGFloat(shown.filter { expandedDeviceIds.contains($0.id) }.count) * 60
        if deviceFilter == nil || deviceFilter == .light {
            height += CGFloat(min(visibleLamps.count, 3)) * 72
            if lamps.contains(where: { $0.capabilities.colorCode != nil }) { height += 144 }
        }
        return height
    }

    // MARK: - Automations

    func runDeviceAutomation(deviceID: String, name: String, command: DeviceCommand) async {
        guard licenseState.entitlements.canUseAutomations else { return }
        guard let device = homeDevices.first(where: { $0.id == deviceID }), device.online else {
            message = L10n.format("automation.device.unavailable", name)
            return
        }
        await perform(command, on: device)
    }

    // MARK: - Home Assistant

    /// Entities actually used, once the free plan limit is applied.
    var activeHomeAssistantEntityIDs: [String] {
        let selected = homeAssistantSettings.selectedEntityIDs
        guard let limit = licenseState.entitlements.maxHomeAssistantEntities else { return selected }
        return Array(selected.prefix(limit))
    }

    var hiddenHomeAssistantEntityCount: Int {
        homeAssistantSettings.selectedEntityIDs.count - activeHomeAssistantEntityIDs.count
    }

    func loadHomeAssistantSettings() {
        do {
            homeAssistantSettings = try homeAssistantSettingsStore.load()
            guard homeAssistantSettings.isConfigured, let url = URL(string: homeAssistantSettings.baseURL) else { return }
            hasHomeAssistantToken = try !homeAssistantSettingsStore.token(for: url).isEmpty
            restartHomeAssistant()
        } catch {
            report(error)
        }
    }

    /// The saved token only serves the address it was typed for.
    func canReuseHomeAssistantToken(for address: String) -> Bool {
        guard hasHomeAssistantToken, let origin = HomeAssistantURL.origin(of: HomeAssistantURL.normalize(address)) else { return false }
        return origin == HomeAssistantURL.origin(of: URL(string: homeAssistantSettings.baseURL))
    }

    /// Checks the address and token before saving anything. A new address first
    /// erases the saved token, which has to be typed again.
    func connectHomeAssistant(address: String, token rawToken: String) async {
        await runBusy {
            guard let url = HomeAssistantURL.normalize(address) else { throw HomeAssistantError.invalidURL }
            let saved = try homeAssistantSettingsStore.token(for: url)
            if saved.isEmpty { endHomeAssistantSession() }
            let typed = rawToken.trimmingCharacters(in: .whitespacesAndNewlines)
            let token = typed.isEmpty ? saved : typed
            guard !token.isEmpty else { throw HomeAssistantError.missingToken }

            let client = HomeAssistantClient(baseURL: url, token: token, session: homeAssistantSession)
            let states = try await client.states()

            var next = homeAssistantSettings
            next.baseURL = url.absoluteString
            try homeAssistantSettingsStore.save(next)
            if !typed.isEmpty { try homeAssistantSettingsStore.saveToken(typed, for: url) }
            homeAssistantSettings = next
            hasHomeAssistantToken = true
            homeAssistantCatalog = Self.catalog(from: states, selected: next.selectedEntityIDs)
            restartHomeAssistant()
            message = L10n.format("ha.connected.count", homeAssistantCatalog.count)
        }
    }

    func disconnectHomeAssistant() {
        do {
            try homeAssistantSettingsStore.clear()
        } catch {
            report(error)
        }
        homeAssistantSettings = HomeAssistantSettings()
        endHomeAssistantSession()
    }

    private func endHomeAssistantSession() {
        homeAssistantRestartTask?.cancel()
        homeAssistantConnection.stop()
        hasHomeAssistantToken = false
        homeAssistantCatalog = []
        homeAssistantStatus = .disconnected
        lightProviders[.homeAssistant] = nil
        replaceDevices(of: .homeAssistant, with: HomeSnapshot())
    }

    func loadHomeAssistantCatalog() async {
        guard homeAssistantSettings.isConfigured, hasHomeAssistantToken else { return }
        do {
            let states = try await makeHomeAssistantClient().states()
            homeAssistantCatalog = Self.catalog(from: states, selected: homeAssistantSettings.selectedEntityIDs)
        } catch {
            report(error)
        }
    }

    var canSelectMoreHomeAssistantEntities: Bool {
        guard let limit = licenseState.entitlements.maxHomeAssistantEntities else { return true }
        return homeAssistantSettings.selectedEntityIDs.count < limit
    }

    func setHomeAssistantEntity(_ entityID: String, isSelected: Bool) {
        var next = homeAssistantSettings
        next.selectedEntityIDs.removeAll { $0 == entityID }
        if isSelected {
            guard canSelectMoreHomeAssistantEntities else {
                message = L10n.format("ha.limit.reached", LicenseEntitlements.freeHomeAssistantEntities)
                return
            }
            next.selectedEntityIDs.append(entityID)
        }
        guard next != homeAssistantSettings else { return }
        homeAssistantSettings = next
        do {
            try homeAssistantSettingsStore.save(next)
        } catch {
            report(error)
        }
        restartHomeAssistant(after: 0.6)
    }

    /// Reconnects with the current address, token and selection. The delay lets
    /// several entities be ticked in a row without reconnecting for each one.
    func restartHomeAssistant(after delay: TimeInterval = 0) {
        homeAssistantConnection.stop()
        homeAssistantRestartTask?.cancel()
        lightProviders[.homeAssistant] = nil

        let active = Set(activeHomeAssistantEntityIDs)
        setDevices(
            lamps: lamps.filter { $0.providerID != .homeAssistant || active.contains($0.nativeID) },
            devices: homeDevices.filter { $0.providerID != .homeAssistant || active.contains($0.nativeID) }
        )

        guard homeAssistantSettings.isConfigured, hasHomeAssistantToken else {
            homeAssistantStatus = .disconnected
            return
        }

        homeAssistantRestartTask = Task { [weak self] in
            if delay > 0 { try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000)) }
            guard !Task.isCancelled else { return }
            self?.startHomeAssistant()
        }
    }

    private func startHomeAssistant() {
        do {
            let client = try makeHomeAssistantClient()
            guard let socketURL = HomeAssistantURL.webSocket(for: client.baseURL),
                  let provider = try makeLightProvider(for: .homeAssistant) as? HomeAssistantProvider else {
                throw HomeAssistantError.invalidURL
            }
            homeAssistantConnection.onStatus = { [weak self] status in
                self?.homeAssistantStatusChanged(status)
            }
            homeAssistantConnection.onSnapshot = { [weak self] snapshot in
                self?.replaceDevices(of: .homeAssistant, with: snapshot)
                self?.lastSyncDate = Date()
            }
            homeAssistantConnection.onUpdate = { [weak self] update in
                self?.applyLive(update)
            }
            homeAssistantConnection.start(
                provider: provider,
                socket: HomeAssistantSocket(url: socketURL, token: client.token, session: homeAssistantSession)
            )
        } catch {
            homeAssistantStatus = .unreachable(error.localizedDescription)
        }
    }

    private func homeAssistantStatusChanged(_ status: HomeAssistantStatus) {
        homeAssistantStatus = status
        switch status {
        case .unreachable, .unauthorized:
            // Greyed out rather than showing a state that may be wrong.
            setDevices(
                lamps: lamps.map { lamp in
                    guard lamp.providerID == .homeAssistant else { return lamp }
                    var next = lamp
                    next.online = false
                    return next
                },
                devices: homeDevices.map { device in
                    guard device.providerID == .homeAssistant else { return device }
                    var next = device
                    next.online = false
                    return next
                }
            )
        case .disconnected, .connecting, .live, .polling:
            break
        }
    }

    func makeHomeAssistantProvider() throws -> HomeAssistantProvider {
        HomeAssistantProvider(client: try makeHomeAssistantClient(), entityIDs: activeHomeAssistantEntityIDs)
    }

    private func makeHomeAssistantClient() throws -> HomeAssistantClient {
        guard let url = URL(string: homeAssistantSettings.baseURL), url.host != nil else {
            throw HomeAssistantError.invalidURL
        }
        let token = try homeAssistantSettingsStore.token(for: url)
        guard !token.isEmpty else { throw HomeAssistantError.missingToken }
        return HomeAssistantClient(baseURL: url, token: token, session: homeAssistantSession)
    }

    /// Page where long-lived access tokens are created.
    func openHomeAssistantProfile(address: String) {
        guard let base = HomeAssistantURL.normalize(address),
              let url = URL(string: "/profile/security", relativeTo: base) else { return }
        NSWorkspace.shared.open(url)
    }

    static func catalog(from states: [HomeAssistantEntity], selected: [String]) -> [HomeAssistantCatalogEntry] {
        var entries = states.compactMap { entity in
            HomeAssistantMapper.kind(of: entity.entityID).map {
                HomeAssistantCatalogEntry(id: entity.entityID, kind: $0, name: entity.name)
            }
        }
        // Entities deleted in Home Assistant still count in the selection: show
        // them so they can be unticked.
        let known = Set(entries.map(\.id))
        for id in selected where !known.contains(id) {
            guard let kind = HomeAssistantMapper.kind(of: id) else { continue }
            entries.append(HomeAssistantCatalogEntry(
                id: id, kind: kind, name: HomeAssistantEntity.fallbackName(for: id), isMissing: true
            ))
        }
        return entries.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    // MARK: - Elgato and Shelly

    func loadLocalDeviceSettings() {
        do {
            elgatoSettings = try elgatoSettingsStore.load()
            shellySettings = try shellySettingsStore.load()
        } catch {
            report(error)
        }
    }

    func addElgatoLight(address: String, name: String) async {
        await runBusy {
            let host = try newHost(address, in: elgatoSettings)
            let detected = try await ElgatoClient().deviceName(host: host)
            var next = elgatoSettings
            next.devices.append(LocalDevice(name: name.isBlank ? detected ?? host : name.trimmed, host: host))
            try await saveElgato(next)
            message = L10n.format("local.added", next.devices.last?.name ?? host)
        }
    }

    func removeElgatoLight(_ device: LocalDevice) async {
        await runBusy {
            var next = elgatoSettings
            next.devices.removeAll { $0.id == device.id }
            try await saveElgato(next)
            message = L10n.format("local.removed", device.name)
        }
    }

    private func saveElgato(_ settings: LocalDeviceSettings) async throws {
        try elgatoSettingsStore.save(settings)
        elgatoSettings = settings
        lightProviders[.elgato] = nil
        try await refreshDevices()
    }

    func addShellyDevice(address: String, name: String) async {
        await runBusy {
            let host = try newHost(address, in: shellySettings)
            // Refuses password-protected devices and anything that is not a Shelly.
            let client = ShellyClient()
            let generation = try await client.generation(host: host)
            guard try await !client.components(host: host, generation: generation).isEmpty else {
                throw LocalDeviceError.unexpectedAnswer(host)
            }
            var next = shellySettings
            next.devices.append(LocalDevice(name: name.isBlank ? host : name.trimmed, host: host))
            try await saveShelly(next)
            message = L10n.format("local.added", next.devices.last?.name ?? host)
        }
    }

    func removeShellyDevice(_ device: LocalDevice) async {
        await runBusy {
            var next = shellySettings
            next.devices.removeAll { $0.id == device.id }
            try await saveShelly(next)
            message = L10n.format("local.removed", device.name)
        }
    }

    private func saveShelly(_ settings: LocalDeviceSettings) async throws {
        try shellySettingsStore.save(settings)
        shellySettings = settings
        lightProviders[.shelly] = nil
        try await refreshDevices()
    }

    private func newHost(_ address: String, in settings: LocalDeviceSettings) throws -> String {
        guard let host = LocalHost.normalize(address) else {
            throw LampControlError.device(L10n.text("local.error.address"))
        }
        guard !settings.devices.contains(where: { $0.host.caseInsensitiveCompare(host) == .orderedSame }) else {
            throw LampControlError.device(L10n.format("local.error.duplicate", host))
        }
        return host
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var isBlank: Bool { trimmed.isEmpty }
}
