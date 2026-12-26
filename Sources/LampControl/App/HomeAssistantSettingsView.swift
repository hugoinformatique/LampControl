import SwiftUI

/// Connection to a Home Assistant instance, then choice of the entities to show.
struct HomeAssistantSettingsView: View {
    @EnvironmentObject private var appState: AppState
    let onOpenPremium: () -> Void

    @State private var address: String
    @State private var token = ""
    @State private var search = ""
    @State private var isEditingConnection: Bool

    /// `draftAddress` opens the form on an address that is not saved yet.
    init(draftAddress: String? = nil, onOpenPremium: @escaping () -> Void) {
        self.onOpenPremium = onOpenPremium
        _address = State(initialValue: draftAddress ?? "")
        _isEditingConnection = State(initialValue: draftAddress != nil)
    }

    private var isConnected: Bool {
        appState.homeAssistantSettings.isConfigured && appState.hasHomeAssistantToken
    }

    /// The only way out is a new token, so the form opens by itself.
    private var isTokenRefused: Bool { appState.homeAssistantStatus == .unauthorized }

    var body: some View {
        VStack(spacing: LCSpacing.sm) {
            connectionCard
            if isConnected { entitiesCard }
        }
        .onAppear {
            if address.isEmpty { address = appState.homeAssistantSettings.baseURL }
        }
        .task(id: isConnected) {
            if isConnected, appState.homeAssistantCatalog.isEmpty { await appState.loadHomeAssistantCatalog() }
        }
    }

    // MARK: - Connection

    private var connectionCard: some View {
        VStack(alignment: .leading, spacing: LCSpacing.sm) {
            HStack(spacing: LCSpacing.sm) {
                LCIconBadge(systemName: "house.fill", size: 36, tint: statusTint, fontSize: 15)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Home Assistant").font(LCTypo.bodySemibold())
                    Text(appState.homeAssistantStatus.title)
                        .font(LCTypo.micro())
                        .foregroundStyle(LCPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if isConnected {
                    Menu {
                        Button(L10n.text("ha.edit")) { isEditingConnection = true }
                        Button(L10n.text("ha.disconnect"), role: .destructive) {
                            appState.disconnectHomeAssistant()
                            address = ""
                            token = ""
                            isEditingConnection = false
                        }
                    } label: {
                        Image(systemName: "ellipsis").font(.system(size: 12, weight: .bold))
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .accessibilityLabel(L10n.text("ha.options"))
                }
            }

            if !isConnected || isEditingConnection || isTokenRefused { connectionForm }
        }
        .padding(LCSpacing.md)
        .lcCard(radius: LCRadius.panel)
    }

    private var canReuseToken: Bool { appState.canReuseHomeAssistantToken(for: address) }

    private var connectionForm: some View {
        VStack(alignment: .leading, spacing: LCSpacing.sm) {
            field("ha.address", icon: "network") {
                TextField("homeassistant.local:8123", text: $address)
            }
            field("ha.token", icon: "key.fill") {
                SecureField(L10n.text(canReuseToken && !isTokenRefused ? "ha.token.saved" : "ha.token.placeholder"), text: $token)
            }
            if appState.hasHomeAssistantToken, !canReuseToken, HomeAssistantURL.normalize(address) != nil {
                HStack(alignment: .firstTextBaseline, spacing: LCSpacing.xs) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(LCPalette.warning)
                        .accessibilityHidden(true)
                    Text("ha.token.address.changed")
                        .foregroundStyle(LCPalette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(LCTypo.micro())
            }

            Button {
                Task { await connect() }
            } label: {
                Text("ha.connect")
                    .font(LCTypo.bodySemibold())
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
            }
            .buttonStyle(LCGlassButtonStyle(prominent: true))
            .disabled(!canConnect)
            .opacity(canConnect ? 1 : 0.55)

            Text("ha.token.hint")
                .font(LCTypo.micro())
                .foregroundStyle(LCPalette.muted)
                .fixedSize(horizontal: false, vertical: true)

            Button("ha.token.open") { appState.openHomeAssistantProfile(address: address) }
                .buttonStyle(.link)
                .font(LCTypo.micro())
                .disabled(HomeAssistantURL.normalize(address) == nil)
        }
        .onSubmit {
            guard canConnect else { return }
            Task { await connect() }
        }
    }

    private func connect() async {
        await appState.connectHomeAssistant(address: address, token: token)
        guard isConnected, appState.message != appState.errorMessage else { return }
        token = ""
        address = appState.homeAssistantSettings.baseURL
        isEditingConnection = false
    }

    private var canConnect: Bool {
        !appState.isBusy
            && HomeAssistantURL.normalize(address) != nil
            && (canReuseToken || !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }

    private func field(_ title: LocalizedStringKey, icon: String, @ViewBuilder input: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: icon)
                .font(LCTypo.microSemibold())
                .foregroundStyle(LCPalette.muted)
            input()
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .padding(.horizontal, LCSpacing.sm)
                .frame(height: 36)
                .lcCard(radius: LCRadius.button, tint: Color.white.opacity(0.08))
        }
    }

    private var statusTint: Color {
        switch appState.homeAssistantStatus {
        case .live, .polling:             return .green
        case .connecting:                 return LCPalette.accent
        case .disconnected:               return LCPalette.muted
        case .unreachable, .unauthorized: return .orange
        }
    }

    // MARK: - Entities

    private var entitiesCard: some View {
        VStack(alignment: .leading, spacing: LCSpacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text("ha.entities.title").font(LCTypo.bodySemibold())
                Spacer()
                Text(selectionText)
                    .font(LCTypo.micro().monospacedDigit())
                    .foregroundStyle(LCPalette.muted)
            }

            if let limit = appState.licenseState.entitlements.maxHomeAssistantEntities {
                Button(action: onOpenPremium) {
                    HStack(spacing: LCSpacing.xs) {
                        Image(systemName: "crown.fill").foregroundStyle(Color.yellow)
                        Text(L10n.format("ha.limit.note", limit))
                            .foregroundStyle(LCPalette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").foregroundStyle(LCPalette.muted)
                    }
                    .font(LCTypo.micro())
                    .padding(LCSpacing.sm)
                    .contentShape(Rectangle())
                }
                .buttonStyle(LCPressableButtonStyle())
                .lcCard(radius: LCRadius.button, tint: Color.yellow.opacity(0.10))
            }

            if appState.homeAssistantCatalog.isEmpty {
                Text("ha.entities.empty")
                    .font(LCTypo.caption())
                    .foregroundStyle(LCPalette.muted)
            } else {
                HStack(spacing: LCSpacing.xs) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(LCPalette.muted)
                    TextField("lamps.search.placeholder", text: $search)
                        .textFieldStyle(.plain)
                        .font(LCTypo.body())
                }
                .padding(.horizontal, LCSpacing.sm)
                .frame(height: 34)
                .lcChip(tint: Color.white.opacity(0.05))

                LazyVStack(spacing: 2) {
                    ForEach(DeviceKind.allCases, id: \.self) { kind in
                        let entries = entries(of: kind)
                        if !entries.isEmpty {
                            LCSectionHeader(title: LocalizedStringKey(kind.title))
                            ForEach(entries, content: row)
                        }
                    }
                }
            }
        }
        .padding(LCSpacing.md)
        .lcCard(radius: LCRadius.panel)
    }

    private var selectionText: String {
        let count = appState.homeAssistantSettings.selectedEntityIDs.count
        if let limit = appState.licenseState.entitlements.maxHomeAssistantEntities {
            return "\(min(count, limit)) / \(limit)"
        }
        return "\(count)"
    }

    private func entries(of kind: DeviceKind) -> [HomeAssistantCatalogEntry] {
        appState.homeAssistantCatalog.filter {
            $0.kind == kind && (search.isEmpty
                || $0.name.localizedCaseInsensitiveContains(search)
                || $0.id.localizedCaseInsensitiveContains(search))
        }
    }

    private func row(_ entry: HomeAssistantCatalogEntry) -> some View {
        let isSelected = appState.homeAssistantSettings.selectedEntityIDs.contains(entry.id)
        let canToggle = isSelected || appState.canSelectMoreHomeAssistantEntities
        let isLocked = isSelected && !appState.activeHomeAssistantEntityIDs.contains(entry.id)
        return Toggle(isOn: Binding(
            get: { isSelected },
            set: { appState.setHomeAssistantEntity(entry.id, isSelected: $0) }
        )) {
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.name)
                    .font(LCTypo.bodyMedium())
                    .lineLimit(1)
                Text(entry.isMissing ? L10n.text("ha.entity.missing") : isLocked ? L10n.text("ha.entity.locked") : entry.id)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(entry.isMissing || isLocked ? LCPalette.warning : LCPalette.muted)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.checkbox)
        .disabled(!canToggle)
        .opacity(canToggle ? 1 : 0.5)
        .padding(.horizontal, LCSpacing.xs)
        .padding(.vertical, 5)
    }
}
