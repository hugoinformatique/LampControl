import XCTest
@testable import LampControl

private final class FakeLights: LightProvider {
    let kind: LightProviderKind
    let displayName = "fake"
    var result: Result<[LampDevice], Error>
    var beforeAnswer: (() async -> Void)?
    private(set) var powerCalls = 0

    init(_ kind: LightProviderKind, _ result: Result<[LampDevice], Error>) {
        self.kind = kind
        self.result = result
    }

    func syncLights() async throws -> [LampDevice] {
        await beforeAnswer?()
        return try result.get()
    }
    func setPower(deviceId: String, value: Bool) async throws -> LampDevice {
        powerCalls += 1
        return try result.get()[0].withPower(value)
    }
    func setBrightness(deviceId: String, value: Int) async throws -> LampDevice { try result.get()[0] }
    func setTemperature(deviceId: String, value: Int) async throws -> LampDevice { try result.get()[0] }
    func setColor(deviceId: String, color: HSVColor) async throws -> LampDevice { try result.get()[0] }
}

private final class FakeHome: HomeProvider {
    let kind: LightProviderKind = .homeAssistant
    let displayName = "fake"
    var device: HomeDevice
    var error: Error?
    private(set) var commands: [DeviceCommand] = []

    init(_ device: HomeDevice) { self.device = device }

    func syncHome() async throws -> HomeSnapshot { HomeSnapshot(devices: [device]) }
    func perform(_ command: DeviceCommand, deviceId: String) async throws -> HomeDevice {
        commands.append(command)
        if let error { throw error }
        device = device.applying(command)
        return device
    }
    func setPower(deviceId: String, value: Bool) async throws -> LampDevice { throw HomeDeviceError.unsupportedCommand }
    func setBrightness(deviceId: String, value: Int) async throws -> LampDevice { throw HomeDeviceError.unsupportedCommand }
    func setTemperature(deviceId: String, value: Int) async throws -> LampDevice { throw HomeDeviceError.unsupportedCommand }
    func setColor(deviceId: String, color: HSVColor) async throws -> LampDevice { throw HomeDeviceError.unsupportedCommand }
}

@MainActor
final class AppStateTests: XCTestCase {
    private let premium = LicenseState(
        tier: .premium, provider: .polar, licenseKey: "k", instanceID: nil, instanceName: nil,
        customerEmail: nil, productName: nil, activatedAt: nil, validatedAt: nil
    )
    private let plug = HomeDevice.stub("switch.ac", .plug(PlugState(isOn: false, watts: nil)))

    // MARK: Free and Premium

    func testFreePlanKeepsItsLampsAndCapsHomeAssistant() {
        let state = AppState(autostart: false)
        state.lamps = [.stub("a", provider: .homeAssistant), .stub("b"), .stub("c"), .stub("d")]
        state.homeAssistantSettings.selectedEntityIDs = ["a", "light.2", "light.3", "light.4", "light.5"]

        XCTAssertEqual(state.visibleLamps.map(\.nativeID), ["a", "b", "c"], "Home Assistant lights must not take the two free lamps")
        XCTAssertEqual(state.hiddenLampCount, 1)
        XCTAssertEqual(state.activeHomeAssistantEntityIDs, ["a", "light.2", "light.3"])
        XCTAssertFalse(state.canSelectMoreHomeAssistantEntities)

        state.licenseState = premium
        XCTAssertEqual(state.visibleLamps.count, 4)
        XCTAssertEqual(state.activeHomeAssistantEntityIDs.count, 5)
    }

    func testDeviceAutomationNeedsPremium() async {
        let state = AppState(autostart: false)
        let home = FakeHome(plug)
        state.lightProviders[.homeAssistant] = home
        state.homeDevices = [plug]
        let action = AutomationAction.deviceCommand(deviceID: plug.id, name: "AC", command: .setPower(true))

        await state.executeAutomationAction(action)
        XCTAssertTrue(home.commands.isEmpty)

        state.licenseState = premium
        state.lightProviders[.homeAssistant] = home
        state.homeDevices = [plug]
        await state.executeAutomationAction(action)
        XCTAssertEqual(home.commands, [.setPower(true)])
    }

    func testSavedAutomationsDoNotRunOnTheFreePlan() async {
        let state = AppState(autostart: false)
        // Fails after counting, so that the widget file of the Mac is left alone.
        let lights = FakeLights(.wiz, .failure(LampControlError.offline))
        state.lightProviders[.wiz] = lights
        state.lamps = [.stub("w")]
        let automation = Automation(name: "Nuit", hour: 23, minute: 0, action: .powerOffAll)
        state.automations = [automation]

        await state.automationIsDue(automation)
        XCTAssertEqual(lights.powerCalls, 0)
        XCTAssertNil(state.automations[0].lastFiredDate)

        state.licenseState = premium
        await state.automationIsDue(automation)
        XCTAssertEqual(lights.powerCalls, 1)
        XCTAssertNotNil(state.automations[0].lastFiredDate)
    }

    // MARK: Sync

    func testLateEntityAppearsAndEmptyFilterIsCleared() {
        let state = AppState(autostart: false)
        state.lamps = [.stub("a")]
        state.applyLive(.device(plug))
        XCTAssertEqual(state.homeDevices, [plug], "Home Assistant can announce an entity after the first sync")

        state.deviceFilter = .light
        state.setDevices(lamps: [], devices: [plug])
        XCTAssertNil(state.deviceFilter, "a filter without a chip to leave it would lock the list")
    }

    func testRemovedBrandDoesNotComeBackFromARunningSync() async throws {
        let state = AppState(autostart: false)
        state.wizSettings.devices = [WizDevice(name: "w", host: "10.0.0.1")]
        let lights = FakeLights(.wiz, .success([.stub("w")]))
        lights.beforeAnswer = { @MainActor in state.wizSettings.devices = [] }
        state.lightProviders[.wiz] = lights

        try await state.refreshDevices()
        XCTAssertEqual(state.lamps, [])
    }

    func testOneFailingBrandDoesNotHideTheOthers() async throws {
        let state = AppState(autostart: false)
        state.wizSettings.devices = [WizDevice(name: "w", host: "10.0.0.1")]
        state.lifxSettings.token = "t"
        let lifx = FakeLights(.lifx, .success([.stub("l", provider: .lifx)]))
        state.lightProviders = [.wiz: FakeLights(.wiz, .success([.stub("w")])), .lifx: lifx]

        try await state.refreshDevices()
        XCTAssertEqual(state.lamps.map(\.nativeID), ["l", "w"])

        lifx.result = .failure(LampControlError.offline)
        try await state.refreshDevices()
        XCTAssertEqual(state.lamps.map(\.nativeID), ["l", "w"], "last known lamps stay")
        XCTAssertEqual(state.failedProviders, [.lifx])

        do {
            try await state.refreshDevices(requiring: .lifx)
            XCTFail("the brand being set up must report its error")
        } catch {}
    }

    func testRefusedCommandIsRolledBackAndExplained() async {
        let state = AppState(autostart: false)
        let home = FakeHome(plug)
        home.error = HomeAssistantError.rejected("nope")
        state.lightProviders[.homeAssistant] = home
        state.homeDevices = [plug]

        let succeeded = await state.perform(.setPower(true), on: plug)
        XCTAssertFalse(succeeded)
        XCTAssertEqual(state.homeDevices, [plug])
        XCTAssertEqual(state.message, state.errorMessage)
    }

    func testCatalogKeepsDeletedSelections() throws {
        let states = [try Fixture.entity("switch.ac"), HomeAssistantEntity(entityID: "lock.front", state: "locked")]
        let catalog = AppState.catalog(from: states, selected: ["switch.ac", "vacuum.old_robot"])
        XCTAssertEqual(catalog.map(\.id), ["switch.ac", "vacuum.old_robot"])
        XCTAssertEqual(catalog.map(\.isMissing), [false, true])
    }
}

@MainActor
final class AutomationTests: XCTestCase {
    func testFilesFromVersion1StillLoad() throws {
        let saved = """
        [{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","name":"Soir","isEnabled":true,"hour":22,"minute":0,"weekdays":[1],
        "action":{"applyScenePreset":{"id":"relax"}}}]
        """
        let automations = try JSONDecoder().decode([Automation].self, from: Data(saved.utf8))
        XCTAssertEqual(automations.first?.action, .applyScenePreset(id: "relax"))
    }

    func testDeviceCommandsSurviveSaving() throws {
        for command: DeviceCommand in [.setPower(true), .setHVACMode(.heatCool), .setTargetTemperature(20.5), .closeCover, .returnToBase, .activate] {
            let action = AutomationAction.deviceCommand(deviceID: "homeAssistant:x", name: "X", command: command)
            XCTAssertEqual(try JSONDecoder().decode(AutomationAction.self, from: JSONEncoder().encode(action)), action)
        }
    }

    func testFiresOncePerMinute() {
        let scheduler = AutomationScheduler()
        var fired = 0
        scheduler.onFire = { _ in fired += 1 }
        let noon = Calendar.current.date(bySettingHour: 12, minute: 0, second: 5, of: Date())!
        scheduler.update(automations: [Automation(name: "Midi", hour: 12, minute: 0, action: .powerOffAll)])
        XCTAssertTrue(scheduler.isRunning, "must start even when automations load after launch")

        scheduler.fireDueAutomations(at: noon)
        scheduler.fireDueAutomations(at: noon.addingTimeInterval(30))
        scheduler.fireDueAutomations(at: noon.addingTimeInterval(60))
        XCTAssertEqual(fired, 1)
        scheduler.fireDueAutomations(at: noon.addingTimeInterval(86_400))
        XCTAssertEqual(fired, 2)
        scheduler.stop()
    }
}

final class LocalizationTests: XCTestCase {
    /// Same keys and same placeholders everywhere: a missing %d crashes or shows garbage.
    func testLanguagesMatch() throws {
        func load(_ language: String) throws -> [String: String] {
            let url = Fixture.resources.appendingPathComponent("\(language).lproj/Localizable.strings")
            return try XCTUnwrap(NSDictionary(contentsOf: url) as? [String: String])
        }
        func placeholders(_ text: String) -> [String] {
            let regex = try! NSRegularExpression(pattern: "%(?:%|[@d])")
            return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).map { (text as NSString).substring(with: $0.range) }
        }
        let french = try load("fr")
        for language in ["en", "es"] {
            let other = try load(language)
            XCTAssertEqual(Set(french.keys).symmetricDifference(other.keys), [])
            for (key, text) in french {
                XCTAssertEqual(placeholders(text), placeholders(other[key] ?? ""), "\(language) \(key)")
            }
        }
    }
}
