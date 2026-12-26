import Foundation

/// Elgato Key Light, Key Light Air, Key Light Mini and Ring Light: HTTP on port
/// 9123, no account. Elgato does not publish this API; it is the one used by its
/// own app and by the Home Assistant integration, and has been stable for years.
struct ElgatoClient: Sendable {
    static let port = 9123
    var http = LocalHTTPClient()

    func deviceName(host: String) async throws -> String? {
        let info = try await http.get(host: host, port: Self.port, path: "/elgato/accessory-info")
        guard let product = info["productName"]?.stringValue else { throw LocalDeviceError.unexpectedAnswer(host) }
        let display = info["displayName"]?.stringValue ?? ""
        return display.isEmpty ? product : display
    }

    func lights(host: String) async throws -> JSONValue {
        try await http.get(host: host, port: Self.port, path: "/elgato/lights")
    }

    func update(host: String, change: [String: JSONValue]) async throws -> JSONValue {
        try await http.put(host: host, port: Self.port, path: "/elgato/lights", body: .object([
            "numberOfLights": .number(1),
            "lights": .array([.object(change)])
        ]))
    }
}

enum ElgatoMapper {
    /// The light counts in mireds, from 143 (7000 K) to 344 (2900 K).
    static let miredRange = 143...344
    static let kelvinRange = NumericCapability(code: "elgato_kelvin", min: 2900, max: 7000, step: 50)

    static func mired(fromKelvin kelvin: Int) -> Int {
        let value = Int((1_000_000 / Double(max(1, kelvin))).rounded())
        return min(miredRange.upperBound, max(miredRange.lowerBound, value))
    }

    static func kelvin(fromMired mired: Int) -> Int {
        let value = 1_000_000 / Double(max(1, mired))
        let stepped = Int((value / 50).rounded()) * 50
        return min(kelvinRange.max, max(kelvinRange.min, stepped))
    }

    static func lamp(from device: LocalDevice, lights: JSONValue?) -> LampDevice {
        let light = lights?["lights"]?.arrayValue?.first
        return LampDevice(
            id: "elgato:\(device.host)",
            providerID: .elgato,
            nativeID: device.host,
            name: device.name.isEmpty ? device.host : device.name,
            online: light != nil,
            power: light?["on"]?.intValue == 1,
            brightness: light?["brightness"]?.intValue,
            temperature: light?["temperature"]?.intValue.map(kelvin(fromMired:)),
            color: nil,
            workMode: nil,
            capabilities: LightCapabilities(
                switchCode: "on",
                brightness: NumericCapability(code: "brightness", min: 1, max: 100, step: 1),
                temperature: kelvinRange,
                colorCode: nil,
                colorValueScale: nil,
                workModeCode: nil
            )
        )
    }
}

actor ElgatoLightProvider: LightProvider {
    nonisolated let kind: LightProviderKind = .elgato
    nonisolated let displayName = LightProviderKind.elgato.title

    private let client: ElgatoClient
    private let settings: LocalDeviceSettings

    init(client: ElgatoClient = ElgatoClient(), settings: LocalDeviceSettings) {
        self.client = client
        self.settings = settings
    }

    func syncLights() async throws -> [LampDevice] {
        var lamps: [LampDevice] = []
        for device in settings.devices {
            lamps.append(ElgatoMapper.lamp(from: device, lights: try? await client.lights(host: device.host)))
        }
        return lamps
    }

    func setPower(deviceId: String, value: Bool) async throws -> LampDevice {
        try await update(deviceId, ["on": .number(value ? 1 : 0)])
    }

    func setBrightness(deviceId: String, value: Int) async throws -> LampDevice {
        try await update(deviceId, ["on": .number(1), "brightness": .number(Double(min(100, max(1, value))))])
    }

    func setTemperature(deviceId: String, value: Int) async throws -> LampDevice {
        try await update(deviceId, ["on": .number(1), "temperature": .number(Double(ElgatoMapper.mired(fromKelvin: value)))])
    }

    func setColor(deviceId: String, color: HSVColor) async throws -> LampDevice {
        throw HomeDeviceError.unsupportedCommand
    }

    private func update(_ host: String, _ change: [String: JSONValue]) async throws -> LampDevice {
        guard let device = settings.devices.first(where: { $0.host == host }) else {
            throw LocalDeviceError.unreachable(host)
        }
        // The answer echoes the resulting state.
        return ElgatoMapper.lamp(from: device, lights: try await client.update(host: host, change: change))
    }
}
