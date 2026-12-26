import Foundation

/// Every integration, including those that expose more than lights (see `HomeProvider`).
enum LightProviderKind: String, Codable, CaseIterable, Hashable, Sendable {
    case homeAssistant
    case tuya
    case philipsHue
    case lifx
    case yeelight
    case govee
    case nanoleaf
    case wiz
    case elgato
    case shelly

    var title: String {
        switch self {
        case .homeAssistant: "Home Assistant"
        case .tuya:      "Tuya / Smart Life"
        case .philipsHue: "Philips Hue"
        case .lifx:      "LIFX"
        case .yeelight:  "Yeelight"
        case .govee:     "Govee"
        case .nanoleaf:  "Nanoleaf"
        case .wiz:       "WiZ (Signify)"
        case .elgato:    "Elgato Key Light"
        case .shelly:    "Shelly"
        }
    }

    var isImplemented: Bool { true }
}

protocol LightProvider: AnyObject {
    var kind: LightProviderKind { get }
    var displayName: String { get }

    func syncLights() async throws -> [LampDevice]
    func setPower(deviceId: String, value: Bool) async throws -> LampDevice
    func setBrightness(deviceId: String, value: Int) async throws -> LampDevice
    func setTemperature(deviceId: String, value: Int) async throws -> LampDevice
    func setColor(deviceId: String, color: HSVColor) async throws -> LampDevice
}
