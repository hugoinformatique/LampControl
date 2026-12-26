import SwiftUI

/// Shared page for brands added by address: Elgato Key Light and Shelly.
struct LocalDevicesSettingsView: View {
    @EnvironmentObject private var appState: AppState
    let title: String
    let icon: String
    let hint: LocalizedStringKey
    let devices: [LocalDevice]
    let onAdd: (_ address: String, _ name: String) async -> Void
    let onRemove: (LocalDevice) async -> Void

    @State private var address = ""
    @State private var name = ""

    var body: some View {
        VStack(spacing: LCSpacing.sm) {
            VStack(alignment: .leading, spacing: LCSpacing.sm) {
                HStack(spacing: LCSpacing.sm) {
                    LCIconBadge(systemName: icon, size: 36, tint: devices.isEmpty ? LCPalette.accent : .green, fontSize: 15)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(LCTypo.bodySemibold())
                        Text(L10n.format("local.count", devices.count))
                            .font(LCTypo.micro())
                            .foregroundStyle(LCPalette.muted)
                    }
                    Spacer(minLength: 0)
                }

                field("local.address", icon: "network", text: $address, prompt: "192.168.1.20")
                field("device.name.placeholder", icon: "tag", text: $name, prompt: "")

                Button(action: add) {
                    Text("local.add")
                        .font(LCTypo.bodySemibold())
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                }
                .buttonStyle(LCGlassButtonStyle(prominent: true))
                .disabled(!canAdd)
                .opacity(canAdd ? 1 : 0.55)

                Text(hint)
                    .font(LCTypo.micro())
                    .foregroundStyle(LCPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(LCSpacing.md)
            .lcCard(radius: LCRadius.panel)
            .onSubmit { if canAdd { add() } }

            if !devices.isEmpty {
                VStack(spacing: LCSpacing.xs) {
                    ForEach(devices, content: row)
                }
                .padding(LCSpacing.sm)
                .lcCard(radius: LCRadius.panel)
            }
        }
    }

    private var canAdd: Bool { !appState.isBusy && LocalHost.normalize(address) != nil }

    private func add() {
        let count = devices.count
        Task {
            await onAdd(address, name)
            // Keep what was typed when the device did not answer.
            if appState.message != appState.errorMessage || count != devices.count {
                address = ""
                name = ""
            }
        }
    }

    private func field(_ title: LocalizedStringKey, icon: String, text: Binding<String>, prompt: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: icon)
                .font(LCTypo.microSemibold())
                .foregroundStyle(LCPalette.muted)
            TextField(title, text: text, prompt: Text(verbatim: prompt))
                .labelsHidden()
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .padding(.horizontal, LCSpacing.sm)
                .frame(height: 36)
                .lcCard(radius: LCRadius.button, tint: Color.white.opacity(0.08))
        }
    }

    private func row(_ device: LocalDevice) -> some View {
        HStack(spacing: LCSpacing.sm) {
            VStack(alignment: .leading, spacing: 2) {
                Text(device.name).font(LCTypo.bodyMedium()).lineLimit(1)
                Text(device.host)
                    .font(.system(size: 10, weight: .medium).monospacedDigit())
                    .foregroundStyle(LCPalette.muted)
            }
            Spacer(minLength: 0)
            Button {
                Task { await onRemove(device) }
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(LCPalette.danger)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(LCGlassButtonStyle(radius: 14))
            .disabled(appState.isBusy)
            .help(L10n.format("local.remove", device.name))
            .accessibilityLabel(L10n.format("local.remove", device.name))
        }
        .padding(.horizontal, LCSpacing.xs)
        .padding(.vertical, LCSpacing.xxs)
    }
}
