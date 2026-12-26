import AppKit
import SwiftUI
import XCTest
@testable import LampControl

/// Draws the real screens to PNG files, for people reviewing without a Mac.
/// Nothing is compared: only runs when `LC_SNAPSHOT_DIR` is set (see build.yml).
@MainActor
final class SnapshotTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        guard let path = ProcessInfo.processInfo.environment["LC_SNAPSHOT_DIR"], !path.isEmpty else {
            throw XCTSkip("LC_SNAPSHOT_DIR is not set")
        }
        directory = URL(fileURLWithPath: path)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        NSApplication.shared.setActivationPolicy(.accessory)
    }

    override func tearDown() {
        LocalizedMainBundle.use(nil)
    }

    func testMenuBar() throws {
        for language in ["fr", "en", "es"] {
            LocalizedMainBundle.use(language)
            try render(screen(LampsView()), home(), "maison-\(language)", height: 1500)
        }
        LocalizedMainBundle.use("fr")
        try render(screen(LampsView()), home(), "maison-sombre", height: 1500, dark: true)
        try render(ControlCenterView(), home(), "popover")

        let opened = home()
        opened.expandedDeviceIds = Set(opened.homeDevices.map(\.id))
        opened.deviceFilter = nil
        try render(screen(LampsView()), opened, "maison-details", height: 1500)
        try render(screen(LampsView()), opened, "maison-details-sombre", height: 1500, dark: true)

        let climate = home()
        climate.deviceFilter = .climate
        try render(ControlCenterView(), climate, "filtre-climat")

        let lampsOnly = AppState(autostart: false)
        lampsOnly.wizSettings.devices = [WizDevice(name: "Salon", host: "10.0.0.1")]
        lampsOnly.lamps = [.stub("salon", name: "Salon"), .stub("bureau", name: "Bureau")]
        try render(ControlCenterView(), lampsOnly, "lampes-seules")
        try render(ControlCenterView(), AppState(autostart: false), "accueil-vide")
    }

    func testSettings() throws {
        LocalizedMainBundle.use("fr")
        let routes: [(SettingsRoute, String)] = [
            (.overview, "apercu"), (.providers, "marques"), (.homeAssistant, "home-assistant"),
            (.elgato, "elgato"), (.shelly, "shelly"), (.automations, "automatisations"), (.premium, "premium")
        ]
        for (route, name) in routes {
            try render(screen(SettingsView(route: route)), home(), "reglages-\(name)", height: 1100)
        }
        try render(screen(SettingsView(route: .homeAssistant)), home(), "reglages-home-assistant-sombre", height: 1100, dark: true)
        try render(screen(SettingsView(route: .homeAssistant)), AppState(autostart: false), "reglages-home-assistant-vide")

        let refused = home()
        refused.homeAssistantStatus = .unauthorized
        try render(screen(SettingsView(route: .homeAssistant)), refused, "reglages-home-assistant-refuse")

        for language in ["fr", "en", "es"] {
            LocalizedMainBundle.use(language)
            let moved = HomeAssistantSettingsView(draftAddress: "https://maison.example.com") {}
            try render(screen(moved), home(), "home-assistant-nouvelle-adresse-\(language)", height: 1100)
        }
        LocalizedMainBundle.use("fr")

        let devices = home().homeDevices
        try render(
            screen(AutomationEditor(isPresented: .constant(true), devices: devices) { _ in }),
            home(), "automatisation-editeur"
        )
    }

    // MARK: Content

    /// Invented household, long names included on purpose.
    private func home() -> AppState {
        let state = AppState(autostart: false)
        state.homeAssistantSettings = HomeAssistantSettings(
            baseURL: "http://homeassistant.local:8123",
            selectedEntityIDs: ["climate.salon", "vacuum.robot", "cover.baie", "switch.cafe"]
        )
        state.hasHomeAssistantToken = true
        state.homeAssistantStatus = .live
        state.homeAssistantCatalog = [
            HomeAssistantCatalogEntry(id: "climate.salon", kind: .climate, name: "Clim salon"),
            HomeAssistantCatalogEntry(id: "cover.baie", kind: .cover, name: "Volet de la grande baie vitrée du séjour"),
            HomeAssistantCatalogEntry(id: "switch.cafe", kind: .plug, name: "Machine à café"),
            HomeAssistantCatalogEntry(id: "switch.tv", kind: .plug, name: "Télévision"),
            HomeAssistantCatalogEntry(id: "vacuum.robot", kind: .vacuum, name: "Robot", isMissing: true)
        ]
        state.elgatoSettings.devices = [LocalDevice(name: "Key Light", host: "192.168.1.40")]
        state.shellySettings.devices = [LocalDevice(name: "Garage", host: "192.168.1.41")]
        state.lamps = [
            .stub("light.salon", provider: .homeAssistant, name: "Salon", color: HSVColor(h: 28, s: 700, v: 800)),
            .stub("192.168.1.40", provider: .elgato, name: "Key Light")
        ]
        var unplugged = HomeDevice.stub("switch.tv", name: "Télévision", .plug(PlugState(isOn: false, watts: nil)))
        unplugged.online = false
        state.homeDevices = [
            .stub("climate.salon", name: "Clim salon", .climate(ClimateState(
                mode: .cool, modes: [.off, .heat, .cool, .heatCool, .auto, .dry, .fanOnly], activity: .cooling,
                currentTemperature: 24.5, targetTemperature: 21.5, targetLow: nil, targetHigh: nil,
                minTemperature: 7, maxTemperature: 35, step: 0.5, supportsTarget: true, supportsRange: false
            ))),
            .stub("climate.etage", name: "Thermostat étage", .climate(ClimateState(
                mode: .heatCool, modes: [.off, .heatCool], activity: .idle,
                currentTemperature: 22, targetTemperature: nil, targetLow: 19, targetHigh: 24,
                minTemperature: 7, maxTemperature: 35, step: 1, supportsTarget: true, supportsRange: true
            ))),
            .stub("cover.baie", name: "Volet de la grande baie vitrée du séjour", .cover(CoverState(motion: .open, position: 60, canStop: true, canSetPosition: true))),
            .stub("cover:0", provider: .shelly, name: "Garage", .cover(CoverState(motion: .closed, position: nil, canStop: false, canSetPosition: false, isGarage: true))),
            .stub("vacuum.robot", name: "Robot", .vacuum(VacuumState(activity: .cleaning, battery: 68, canStart: true, canPause: true, canReturn: true))),
            .stub("relay:0", provider: .shelly, name: "Machine à café", .plug(PlugState(isOn: true, watts: 1240))),
            unplugged,
            .stub("fan.chambre", name: "Ventilateur chambre", .fan(FanState(isOn: true, percentage: 66, percentageStep: 33.3, canSetSpeed: true))),
            .stub("scene.cinema", name: "Soirée cinéma", .scene(SceneState(isScript: false, isRunning: false))),
            .stub("script.arrosage", name: "Arrosage du potager", .scene(SceneState(isScript: true, isRunning: true)))
        ]
        return state
    }

    private func screen(_ content: some View) -> some View {
        ZStack(alignment: .top) {
            LCBackdrop()
            content.padding(LCSpacing.md)
        }
        .foregroundStyle(LCPalette.ink)
    }

    // MARK: Drawing

    private func render(_ view: some View, _ state: AppState, _ name: String, height: CGFloat? = nil, dark: Bool = false) throws {
        let size = NSSize(width: state.preferredPopoverSize.width, height: height ?? state.preferredPopoverSize.height)
        let window = KeyWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        let host = NSHostingView(rootView: view.environmentObject(state).frame(width: size.width, height: size.height))
        host.frame = NSRect(origin: .zero, size: size)
        window.contentView = host
        NSApplication.shared.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        RunLoop.main.run(until: Date().addingTimeInterval(0.6))

        // The window server is the only one to draw glass and materials.
        let file = directory.appendingPathComponent("\(name).png")
        let capture = Process()
        capture.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        capture.arguments = ["-x", "-o", "-l\(window.windowNumber)", file.path]
        try capture.run()
        capture.waitUntilExit()
        window.close()

        let image = try XCTUnwrap(NSBitmapImageRep(data: Data(contentsOf: file)), "\(name): no capture")
        var colors = Set<NSColor>()
        for x in stride(from: 0, to: image.pixelsWide, by: 7) {
            for y in stride(from: 0, to: image.pixelsHigh, by: 7) { image.colorAt(x: x, y: y).map { _ = colors.insert($0) } }
        }
        XCTAssertGreaterThan(colors.count, 20, "\(name): blank capture")
    }
}

/// Switches and checkboxes are grey in a window that is not key.
private final class KeyWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

/// Strings come from `Bundle.main`, which is the test runner here.
private final class LocalizedMainBundle: Bundle, @unchecked Sendable {
    nonisolated(unsafe) private static var strings: Bundle?

    static func use(_ language: String?) {
        strings = language.flatMap { Bundle(url: Fixture.resources.appendingPathComponent("\($0).lproj")) }
        guard !(Bundle.main is LocalizedMainBundle) else { return }
        object_setClass(Bundle.main, LocalizedMainBundle.self)

        // SwiftUI resolves `Text("key")` through other methods of the same family.
        let plain: @convention(block) (Bundle, String, String?, String?, [String]) -> NSString = { bundle, key, value, table, _ in
            bundle.localizedString(forKey: key, value: value, table: table) as NSString
        }
        let attributed: @convention(block) (Bundle, String, String?, String?) -> NSAttributedString = { bundle, key, value, table in
            NSAttributedString(string: bundle.localizedString(forKey: key, value: value, table: table))
        }
        for (name, block) in [
            ("localizedStringForKey:value:table:localizations:", plain as Any),
            ("localizedAttributedStringForKey:value:table:", attributed as Any)
        ] {
            let selector = NSSelectorFromString(name)
            guard let method = class_getInstanceMethod(Bundle.self, selector) else { continue }
            class_addMethod(LocalizedMainBundle.self, selector, imp_implementationWithBlock(block), method_getTypeEncoding(method))
        }
    }

    override func localizedString(forKey key: String, value: String?, table: String?) -> String {
        guard let strings = Self.strings else { return super.localizedString(forKey: key, value: value, table: table) }
        return strings.localizedString(forKey: key, value: value, table: table)
    }
}
