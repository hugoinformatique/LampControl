import SwiftUI

/// Kind filter shown above the list once there is more than lights.
struct DeviceFilterBar: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: LCSpacing.xs) {
                chip(nil, title: L10n.text("kind.all"), icon: "house.fill")
                ForEach(appState.availableDeviceKinds, id: \.self) { kind in
                    chip(kind, title: kind.title, icon: kind.icon)
                }
            }
            .padding(.horizontal, 1)
            .padding(.vertical, 1)
        }
    }

    private func chip(_ kind: DeviceKind?, title: String, icon: String) -> some View {
        let isSelected = appState.deviceFilter == kind
        return Button {
            withAnimation(LCAnimation.snap) { appState.deviceFilter = kind }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 11, weight: .semibold))
                Text(title).font(LCTypo.microSemibold())
            }
            .foregroundStyle(isSelected ? LCPalette.ink : LCPalette.muted)
            .padding(.horizontal, LCSpacing.sm)
            .frame(height: 28)
            .lcChip(tint: isSelected ? LCPalette.accent.opacity(0.30) : Color.white.opacity(0.05))
        }
        .buttonStyle(LCPressableButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Everything that is not a light, one section per kind.
struct HomeDevicesSection: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        LazyVStack(spacing: LCSpacing.xs) {
            ForEach(shownKinds, id: \.self) { kind in
                let devices = appState.devices(of: kind)
                if !devices.isEmpty {
                    if appState.deviceFilter == nil {
                        LCSectionHeader(title: LocalizedStringKey(kind.title))
                    }
                    if kind == .scene {
                        sceneGrid(devices)
                    } else {
                        ForEach(devices) { HomeDeviceRow(device: $0) }
                    }
                }
            }
        }
    }

    private var shownKinds: [DeviceKind] {
        if let filter = appState.deviceFilter { return [filter] }
        return DeviceKind.allCases.filter { $0 != .light }
    }

    private func sceneGrid(_ scenes: [HomeDevice]) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: LCSpacing.xs), GridItem(.flexible())], spacing: LCSpacing.xs) {
            ForEach(scenes) { SceneButton(device: $0) }
        }
    }
}

// MARK: - Row

/// Same anatomy as a lamp row: icon, name, state, then the control used most.
/// Finer settings sit behind the chevron.
private struct HomeDeviceRow: View {
    @EnvironmentObject private var appState: AppState
    let device: HomeDevice

    var body: some View {
        VStack(spacing: LCSpacing.sm) {
            HStack(spacing: LCSpacing.xs) {
                summary
                control
                if hasDetails { detailsButton }
            }
            if hasDetails, isExpanded {
                details.transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, LCSpacing.sm)
        .padding(.vertical, LCSpacing.xs + 2)
        .lcCard(radius: LCRadius.card, tint: device.isActive ? Color.white.opacity(0.10) : nil)
        .animation(LCAnimation.standard, value: isExpanded)
    }

    private var isExpanded: Bool { appState.expandedDeviceIds.contains(device.id) }

    // MARK: Summary

    private var summary: some View {
        HStack(spacing: LCSpacing.sm) {
            Image(systemName: device.icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(device.isActive ? device.tint : LCPalette.muted)
                .frame(width: 32, height: 32)
                .lcCard(radius: 16, tint: device.isActive ? device.tint.opacity(0.18) : Color.white.opacity(0.05))
                .opacity(device.online ? 1 : 0.52)

            VStack(alignment: .leading, spacing: 2) {
                Text(device.name)
                    .font(LCTypo.bodySemibold())
                    .foregroundStyle(device.online ? LCPalette.ink : LCPalette.muted)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text(device.statusText)
                    .font(LCTypo.micro())
                    .foregroundStyle(isFaulty ? LCPalette.danger : LCPalette.muted)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .help(device.name)
        .accessibilityElement(children: .combine)
    }

    private var isFaulty: Bool {
        guard device.online, case .vacuum(let vacuum) = device.state else { return false }
        return vacuum.activity == .error
    }

    // MARK: Main control

    @ViewBuilder
    private var control: some View {
        Group {
            switch device.state {
            case .plug(let plug):
                powerToggle(plug.isOn)
            case .fan(let fan):
                powerToggle(fan.isOn)
            case .climate(let climate):
                if climate.mode != .off, climate.supportsTarget, !climate.usesRange, let target = climate.targetTemperature {
                    TemperatureStepper(value: target, climate: climate, label: device.name) { value in
                        await appState.perform(.setTargetTemperature(value), on: device)
                    }
                } else if climate.usesRange, climate.mode != .off, let low = climate.targetLow, let high = climate.targetHigh {
                    Text("\(L10n.temperature(low)) / \(L10n.temperature(high))")
                        .font(.system(size: 13, weight: .semibold).monospacedDigit())
                }
            case .cover(let cover):
                coverButtons(cover)
            case .vacuum(let vacuum):
                vacuumButtons(vacuum)
            case .scene:
                EmptyView()
            }
        }
        .disabled(!device.online)
        .opacity(device.online ? 1 : 0.45)
    }

    private func powerToggle(_ isOn: Bool) -> some View {
        Toggle(device.name, isOn: Binding(
            get: { isOn },
            set: { value in Task { await appState.perform(.setPower(value), on: device) } }
        ))
        .labelsHidden()
        .toggleStyle(.switch)
        .controlSize(.small)
        .tint(LCPalette.accent)
    }

    private func coverButtons(_ cover: CoverState) -> some View {
        HStack(spacing: LCSpacing.xxs) {
            commandButton(.openCover, isDisabled: cover.isFullyOpen)
            // Always available: many motors never report that they are moving.
            if cover.canStop { commandButton(.stopCover) }
            commandButton(.closeCover, isDisabled: cover.isFullyClosed)
        }
    }

    private func vacuumButtons(_ vacuum: VacuumState) -> some View {
        HStack(spacing: LCSpacing.xxs) {
            if vacuum.activity == .cleaning, vacuum.canPause {
                commandButton(.pauseCleaning)
            } else if vacuum.canStart {
                commandButton(.startCleaning, isDisabled: vacuum.activity == .cleaning)
            }
            if vacuum.canReturn {
                commandButton(.returnToBase, isDisabled: vacuum.activity == .docked || vacuum.activity == .returning)
            }
        }
    }

    private func commandButton(_ command: DeviceCommand, isDisabled: Bool = false) -> some View {
        DeviceIconButton(icon: command.icon, label: command.title) {
            Task { await appState.perform(command, on: device) }
        }
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.4 : 1)
    }

    // MARK: Details

    private var hasDetails: Bool {
        guard device.online else { return false }
        switch device.state {
        case .climate(let climate): return climate.modes.count > 1 || climate.usesRange
        case .cover(let cover):     return cover.canSetPosition && cover.position != nil
        case .fan(let fan):         return fan.canSetSpeed
        case .plug, .vacuum, .scene: return false
        }
    }

    private var detailsButton: some View {
        DeviceIconButton(
            icon: isExpanded ? "chevron.up" : "chevron.down",
            label: L10n.text(isExpanded ? "lamps.hide.options" : "lamps.show.options"),
            isQuiet: true
        ) {
            withAnimation(LCAnimation.standard) { appState.toggleDeviceDetails(device) }
        }
    }

    @ViewBuilder
    private var details: some View {
        switch device.state {
        case .climate(let climate):
            VStack(spacing: LCSpacing.sm) {
                if climate.usesRange, climate.mode != .off, let low = climate.targetLow, let high = climate.targetHigh {
                    rangeSteppers(climate, low: low, high: high)
                }
                modePicker(climate)
            }
        case .cover(let cover):
            PercentSlider(value: cover.position ?? 0, icon: "blinds.horizontal.open", label: L10n.text("cover.position")) {
                await appState.perform(.setCoverPosition($0), on: device)
            }
        case .fan(let fan):
            PercentSlider(
                value: fan.isOn ? fan.percentage ?? 0 : 0,
                step: fan.percentageStep,
                icon: "fan.fill",
                label: L10n.text("fan.speed")
            ) {
                await appState.perform(.setFanSpeed($0), on: device)
            }
        case .plug, .vacuum, .scene:
            EmptyView()
        }
    }

    private func modePicker(_ climate: ClimateState) -> some View {
        // Heat pumps have up to seven modes: beyond four, names no longer fit on one row.
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: LCSpacing.xxs),
            count: min(4, max(1, climate.modes.count))
        )
        return LazyVGrid(columns: columns, spacing: LCSpacing.xxs) {
            ForEach(climate.modes, id: \.self) { mode in
                let isSelected = climate.mode == mode
                Button {
                    Task { await appState.perform(.setHVACMode(mode), on: device) }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: mode.icon).font(.system(size: 12, weight: .semibold))
                        Text(mode.title)
                            .font(.system(size: 10, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(isSelected ? mode.tint : LCPalette.muted)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .lcCard(radius: LCRadius.button, tint: isSelected ? mode.tint.opacity(0.20) : Color.white.opacity(0.04))
                }
                .buttonStyle(LCPressableButtonStyle())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    private func rangeSteppers(_ climate: ClimateState, low: Double, high: Double) -> some View {
        HStack(spacing: LCSpacing.sm) {
            TemperatureStepper(value: low, climate: climate, label: L10n.text("climate.low"), showsLabel: true) { value in
                await appState.perform(.setTargetRange(low: min(value, high - climate.step), high: high), on: device)
            }
            Spacer(minLength: 0)
            TemperatureStepper(value: high, climate: climate, label: L10n.text("climate.high"), showsLabel: true) { value in
                await appState.perform(.setTargetRange(low: low, high: max(value, low + climate.step)), on: device)
            }
        }
    }
}

// MARK: - Controls

private struct DeviceIconButton: View {
    let icon: String
    let label: String
    var isQuiet = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(isQuiet ? LCPalette.muted : LCPalette.ink)
                .frame(width: 28, height: 28)
                .lcCard(radius: 14, tint: Color.white.opacity(0.06))
        }
        .buttonStyle(LCPressableButtonStyle())
        .help(label)
        .accessibilityLabel(label)
    }
}

/// Minus, value, plus. Several quick clicks send a single command, so a
/// heat pump does not receive one order per half degree.
private struct TemperatureStepper: View {
    let value: Double
    let climate: ClimateState
    let label: String
    var showsLabel = false
    let onCommit: (Double) async -> Void

    @State private var draft: Double?
    @State private var pending: Task<Void, Never>?

    var body: some View {
        HStack(spacing: LCSpacing.xxs) {
            if showsLabel {
                Text(label)
                    .font(LCTypo.micro())
                    .foregroundStyle(LCPalette.muted)
            }
            DeviceIconButton(icon: "minus", label: L10n.text("climate.lower")) { nudge(-climate.step) }
                .disabled(shown <= climate.minTemperature)
            Text(L10n.temperature(shown))
                .font(.system(size: 15, weight: .semibold).monospacedDigit())
                .foregroundStyle(LCPalette.ink)
                .contentTransition(.numericText())
                .frame(minWidth: 44)
            DeviceIconButton(icon: "plus", label: L10n.text("climate.raise")) { nudge(climate.step) }
                .disabled(shown >= climate.maxTemperature)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(L10n.temperature(shown))
        .accessibilityAdjustableAction { direction in
            nudge(direction == .increment ? climate.step : -climate.step)
        }
    }

    private var shown: Double { draft ?? value }

    private func nudge(_ delta: Double) {
        let next = climate.clamped(shown + delta)
        withAnimation(LCAnimation.snap) { draft = next }
        pending?.cancel()
        pending = Task {
            try? await Task.sleep(nanoseconds: 700_000_000)
            guard !Task.isCancelled else { return }
            await onCommit(next)
            // A newer click owns the draft now.
            if !Task.isCancelled { draft = nil }
        }
    }
}

/// Native slider that only sends the value on release.
private struct PercentSlider: View {
    let value: Int
    var step: Double = 1
    let icon: String
    let label: String
    let onCommit: (Int) async -> Void

    @State private var draft: Double?

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(LCPalette.muted)
                .frame(width: 14)

            Slider(
                value: Binding(get: { draft ?? Double(value) }, set: { draft = rounded($0) }),
                in: 0...100,
                onEditingChanged: { isEditing in
                    guard !isEditing, let draft else { return }
                    Task {
                        await onCommit(Int(draft.rounded()))
                        self.draft = nil
                    }
                }
            )
            .controlSize(.small)
            .accessibilityLabel(label)

            Text(L10n.percent(Int((draft ?? Double(value)).rounded())))
                .font(.system(size: 11, weight: .semibold).monospacedDigit())
                .foregroundStyle(LCPalette.muted)
                .frame(width: 42, alignment: .trailing)
        }
    }

    /// Fans often have three or four speeds: stick to them.
    private func rounded(_ raw: Double) -> Double {
        guard step > 1 else { return raw }
        return min(100, (raw / step).rounded() * step)
    }
}

private struct SceneButton: View {
    @EnvironmentObject private var appState: AppState
    let device: HomeDevice
    @State private var didRun = false

    var body: some View {
        Button {
            Task {
                guard await appState.perform(.activate, on: device) else { return }
                withAnimation(LCAnimation.snap) { didRun = true }
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                withAnimation(LCAnimation.fade) { didRun = false }
            }
        } label: {
            HStack(spacing: LCSpacing.xs) {
                Image(systemName: didRun ? "checkmark.circle.fill" : (device.isActive ? "hourglass" : "play.circle.fill"))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(didRun ? LCPalette.success : LCPalette.accent)
                    .frame(width: 18)
                Text(device.name)
                    .font(LCTypo.bodyMedium())
                    .foregroundStyle(LCPalette.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, LCSpacing.sm)
            .frame(height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(LCPressableButtonStyle())
        .lcCard(radius: LCRadius.button)
        .disabled(!device.online)
        .opacity(device.online ? 1 : 0.52)
        .help(L10n.format("scene.run", device.name))
        .accessibilityLabel(L10n.format("scene.run", device.name))
    }
}

// MARK: - Colours

extension HVACMode {
    var tint: Color {
        switch self {
        case .heat:              return .orange
        case .cool:              return .blue
        case .dry:               return .teal
        case .heatCool, .auto:   return .green
        case .fanOnly:           return .cyan
        case .off:               return LCPalette.ink
        }
    }
}

extension HomeDevice {
    var tint: Color {
        guard case .climate(let climate) = state else { return LCPalette.accent }
        switch climate.activity {
        case .heating, .preheating: return .orange
        case .cooling:              return .blue
        default:                    return climate.mode.tint
        }
    }
}
