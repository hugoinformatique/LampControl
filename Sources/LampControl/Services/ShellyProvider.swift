import Foundation

/// Local HTTP API of Shelly devices, both documented by Shelly:
/// Gen1 https://shelly-api-docs.shelly.cloud/gen1/
/// Gen2 and later (RPC) https://shelly-api-docs.shelly.cloud/gen2/
enum ShellyGeneration: Sendable {
    case gen1
    case rpc
}

struct ShellyClient: Sendable {
    var http = LocalHTTPClient()

    func generation(host: String) async throws -> ShellyGeneration {
        let info = try await http.get(host: host, path: "/shelly")
        // Gen1 has "type" and "auth", later generations "gen" and "auth_en".
        guard info["mac"]?.stringValue != nil else { throw LocalDeviceError.unexpectedAnswer(host) }
        if info["auth"]?.boolValue == true || info["auth_en"]?.boolValue == true {
            throw LocalDeviceError.passwordProtected(host)
        }
        return (info["gen"]?.intValue ?? 1) >= 2 ? .rpc : .gen1
    }

    func components(host: String, generation: ShellyGeneration) async throws -> [ShellyComponent] {
        switch generation {
        case .gen1:
            let settings = try await http.get(host: host, path: "/settings")
            let status = try await http.get(host: host, path: "/status")
            return ShellyMapper.gen1Components(settings: settings, status: status)
        case .rpc:
            let config = try await http.get(host: host, path: "/rpc/Shelly.GetConfig")
            let status = try await http.get(host: host, path: "/rpc/Shelly.GetStatus")
            return ShellyMapper.rpcComponents(config: config, status: status)
        }
    }

    func send(_ request: ShellyRequest, host: String) async throws {
        _ = try await http.get(host: host, path: request.path, query: request.query)
    }
}

struct ShellyRequest: Equatable, Sendable {
    let path: String
    let query: [String: String]
}

/// One output of a device: a Shelly 2PM has two relays, or one cover.
struct ShellyComponent: Equatable, Sendable {
    enum State: Equatable, Sendable {
        case relay(isOn: Bool, watts: Double?)
        case cover(CoverState)
        case light(isOn: Bool, brightness: Int?)
    }

    let index: Int
    var name: String?
    var state: State

    var key: String {
        switch state {
        case .relay: return "relay:\(index)"
        case .cover: return "cover:\(index)"
        case .light: return "light:\(index)"
        }
    }
}

enum ShellyMapper {
    static func gen1Components(settings: JSONValue, status: JSONValue) -> [ShellyComponent] {
        // A Shelly 2.5 lists relays and rollers whatever its mode: only one is real.
        if settings["mode"]?.stringValue == "roller", let rollers = status["rollers"]?.arrayValue {
            return rollers.enumerated().map { index, roller in
                ShellyComponent(
                    index: index,
                    name: name(settings["rollers"]?.arrayValue, index) ?? settings["name"]?.stringValue,
                    state: .cover(gen1Cover(roller))
                )
            }
        }

        var components: [ShellyComponent] = []
        for (index, light) in (status["lights"]?.arrayValue ?? []).enumerated() {
            components.append(ShellyComponent(
                index: index,
                name: name(settings["lights"]?.arrayValue, index),
                state: .light(isOn: light["ison"]?.boolValue ?? false, brightness: light["brightness"]?.intValue)
            ))
        }
        let meters = status["meters"]?.arrayValue ?? []
        for (index, relay) in (status["relays"]?.arrayValue ?? []).enumerated() {
            // Devices without a meter still list one, flagged invalid or always at 0.
            let meter = index < meters.count ? meters[index] : nil
            let watts = meter?["is_valid"]?.boolValue == true ? meter?["power"]?.doubleValue : nil
            components.append(ShellyComponent(
                index: index,
                name: name(settings["relays"]?.arrayValue, index),
                state: .relay(isOn: relay["ison"]?.boolValue ?? false, watts: watts.flatMap { $0 > 0 ? $0 : nil })
            ))
        }
        return components.map { inheritName($0, from: settings["name"]?.stringValue, alone: components.count == 1) }
    }

    private static func gen1Cover(_ roller: JSONValue) -> CoverState {
        let positioning = roller["positioning"]?.boolValue ?? false
        let position = positioning ? roller["current_pos"]?.intValue.flatMap { (0...100).contains($0) ? $0 : nil } : nil
        let motion: CoverMotion
        switch roller["state"]?.stringValue {
        case "open":  motion = .opening
        case "close": motion = .closing
        default:
            motion = position == 0 ? .closed : (position == nil ? .stopped : .open)
        }
        return CoverState(motion: motion, position: position, canStop: true, canSetPosition: positioning)
    }

    static func rpcComponents(config: JSONValue, status: JSONValue) -> [ShellyComponent] {
        var components: [ShellyComponent] = []
        for key in (status.objectValue ?? [:]).keys.sorted() {
            let parts = key.split(separator: ":")
            guard parts.count == 2, let index = Int(parts[1]), let value = status[key] else { continue }
            let name = config[key]?["name"]?.stringValue
            switch parts[0] {
            case "switch":
                components.append(ShellyComponent(index: index, name: name, state: .relay(
                    isOn: value["output"]?.boolValue ?? false,
                    watts: value["apower"]?.doubleValue
                )))
            case "light":
                components.append(ShellyComponent(index: index, name: name, state: .light(
                    isOn: value["output"]?.boolValue ?? false,
                    brightness: value["brightness"]?.intValue
                )))
            case "cover":
                components.append(ShellyComponent(index: index, name: name, state: .cover(CoverState(
                    motion: CoverMotion(rawValue: value["state"]?.stringValue ?? "") ?? .stopped,
                    position: value["current_pos"]?.intValue,
                    canStop: true,
                    canSetPosition: value["pos_control"]?.boolValue ?? false
                ))))
            default:
                continue
            }
        }
        let deviceName = config["sys"]?["device"]?["name"]?.stringValue
        return components.map { inheritName($0, from: deviceName, alone: components.count == 1) }
    }

    private static func name(_ list: [JSONValue]?, _ index: Int) -> String? {
        guard let list, index < list.count, let name = list[index]["name"]?.stringValue, !name.isEmpty else { return nil }
        return name
    }

    private static func inheritName(_ component: ShellyComponent, from device: String?, alone: Bool) -> ShellyComponent {
        var next = component
        if next.name?.isEmpty != false, alone, let device, !device.isEmpty { next.name = device }
        return next
    }

    // MARK: - Commands

    static func power(_ value: Bool, key: String, generation: ShellyGeneration) -> ShellyRequest? {
        guard let (type, index) = split(key) else { return nil }
        switch (generation, type) {
        case (.gen1, "relay"): return ShellyRequest(path: "/relay/\(index)", query: ["turn": value ? "on" : "off"])
        case (.gen1, "light"): return ShellyRequest(path: "/light/\(index)", query: ["turn": value ? "on" : "off"])
        case (.rpc, "relay"):  return ShellyRequest(path: "/rpc/Switch.Set", query: ["id": "\(index)", "on": "\(value)"])
        case (.rpc, "light"):  return ShellyRequest(path: "/rpc/Light.Set", query: ["id": "\(index)", "on": "\(value)"])
        default:               return nil
        }
    }

    static func brightness(_ value: Int, key: String, generation: ShellyGeneration) -> ShellyRequest? {
        guard let (type, index) = split(key), type == "light" else { return nil }
        let percent = "\(min(100, max(1, value)))"
        switch generation {
        case .gen1: return ShellyRequest(path: "/light/\(index)", query: ["turn": "on", "brightness": percent])
        case .rpc:  return ShellyRequest(path: "/rpc/Light.Set", query: ["id": "\(index)", "on": "true", "brightness": percent])
        }
    }

    static func request(for command: DeviceCommand, key: String, generation: ShellyGeneration) -> ShellyRequest? {
        if case .setPower(let value) = command { return power(value, key: key, generation: generation) }
        guard let (type, index) = split(key), type == "cover" else { return nil }

        switch (generation, command) {
        case (.gen1, .openCover):  return ShellyRequest(path: "/roller/\(index)", query: ["go": "open"])
        case (.gen1, .closeCover): return ShellyRequest(path: "/roller/\(index)", query: ["go": "close"])
        case (.gen1, .stopCover):  return ShellyRequest(path: "/roller/\(index)", query: ["go": "stop"])
        case (.gen1, .setCoverPosition(let position)):
            return ShellyRequest(path: "/roller/\(index)", query: ["go": "to_pos", "roller_pos": "\(min(100, max(0, position)))"])
        case (.rpc, .openCover):   return ShellyRequest(path: "/rpc/Cover.Open", query: ["id": "\(index)"])
        case (.rpc, .closeCover):  return ShellyRequest(path: "/rpc/Cover.Close", query: ["id": "\(index)"])
        case (.rpc, .stopCover):   return ShellyRequest(path: "/rpc/Cover.Stop", query: ["id": "\(index)"])
        case (.rpc, .setCoverPosition(let position)):
            return ShellyRequest(path: "/rpc/Cover.GoToPosition", query: ["id": "\(index)", "pos": "\(min(100, max(0, position)))"])
        default:
            return nil
        }
    }

    private static func split(_ key: String) -> (type: String, index: Int)? {
        let parts = key.split(separator: ":")
        guard parts.count == 2, let index = Int(parts[1]) else { return nil }
        return (String(parts[0]), index)
    }

    // MARK: - Models

    static func snapshot(of device: LocalDevice, components: [ShellyComponent], online: Bool) -> HomeSnapshot {
        var snapshot = HomeSnapshot()
        for component in components {
            let nativeID = "\(device.host)#\(component.key)"
            let base = device.name.isEmpty ? device.host : device.name
            let name = component.name ?? (components.count > 1 ? "\(base) \(component.index + 1)" : base)

            switch component.state {
            case .light(let isOn, let brightness):
                snapshot.lamps.append(LampDevice(
                    id: "shelly:\(nativeID)", providerID: .shelly, nativeID: nativeID, name: name,
                    online: online, power: isOn, brightness: brightness, temperature: nil, color: nil, workMode: nil,
                    capabilities: LightCapabilities(
                        switchCode: "on",
                        brightness: brightness == nil ? nil : NumericCapability(code: "brightness", min: 1, max: 100, step: 1),
                        temperature: nil, colorCode: nil, colorValueScale: nil, workModeCode: nil
                    )
                ))
            case .relay(let isOn, let watts):
                snapshot.devices.append(HomeDevice(
                    id: "shelly:\(nativeID)", providerID: .shelly, nativeID: nativeID, name: name,
                    online: online, state: .plug(PlugState(isOn: isOn, watts: watts))
                ))
            case .cover(let cover):
                snapshot.devices.append(HomeDevice(
                    id: "shelly:\(nativeID)", providerID: .shelly, nativeID: nativeID, name: name,
                    online: online, state: .cover(cover)
                ))
            }
        }
        return snapshot
    }
}

actor ShellyProvider: HomeProvider {
    nonisolated let kind: LightProviderKind = .shelly
    nonisolated let displayName = LightProviderKind.shelly.title

    private let client: ShellyClient
    private let settings: LocalDeviceSettings
    private var generations: [String: ShellyGeneration] = [:]
    private var lastComponents: [String: [ShellyComponent]] = [:]
    private var lamps: [String: LampDevice] = [:]
    private var devices: [String: HomeDevice] = [:]

    init(client: ShellyClient = ShellyClient(), settings: LocalDeviceSettings) {
        self.client = client
        self.settings = settings
    }

    func syncHome() async throws -> HomeSnapshot {
        var result = HomeSnapshot()
        for device in settings.devices {
            let components = try? await read(device.host)
            // An unplugged device keeps its rows, greyed out, once we know it.
            let known = components ?? lastComponents[device.host] ?? []
            lastComponents[device.host] = known
            let snapshot = ShellyMapper.snapshot(of: device, components: known, online: components != nil)
            result.lamps += snapshot.lamps
            result.devices += snapshot.devices
        }
        lamps = Dictionary(result.lamps.map { ($0.nativeID, $0) }, uniquingKeysWith: { first, _ in first })
        devices = Dictionary(result.devices.map { ($0.nativeID, $0) }, uniquingKeysWith: { first, _ in first })
        return result
    }

    private func read(_ host: String) async throws -> [ShellyComponent] {
        let generation = try await generation(of: host)
        return try await client.components(host: host, generation: generation)
    }

    private func generation(of host: String) async throws -> ShellyGeneration {
        if let known = generations[host] { return known }
        let generation = try await client.generation(host: host)
        generations[host] = generation
        return generation
    }

    func perform(_ command: DeviceCommand, deviceId: String) async throws -> HomeDevice {
        guard let device = devices[deviceId] else { throw HomeDeviceError.unsupportedCommand }
        try await send(deviceId) { ShellyMapper.request(for: command, key: $0, generation: $1) }
        let updated = device.applying(command)
        devices[deviceId] = updated
        return updated
    }

    func setPower(deviceId: String, value: Bool) async throws -> LampDevice {
        try await send(deviceId) { ShellyMapper.power(value, key: $0, generation: $1) }
        return try update(deviceId) { $0.withPower(value) }
    }

    func setBrightness(deviceId: String, value: Int) async throws -> LampDevice {
        let percent = min(100, max(1, value))
        try await send(deviceId) { ShellyMapper.brightness(percent, key: $0, generation: $1) }
        return try update(deviceId) { $0.withPower(true).withBrightness(percent) }
    }

    func setTemperature(deviceId: String, value: Int) async throws -> LampDevice {
        throw HomeDeviceError.unsupportedCommand
    }

    func setColor(deviceId: String, color: HSVColor) async throws -> LampDevice {
        throw HomeDeviceError.unsupportedCommand
    }

    private func send(_ deviceId: String, _ make: (String, ShellyGeneration) -> ShellyRequest?) async throws {
        let parts = deviceId.split(separator: "#", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { throw HomeDeviceError.unsupportedCommand }
        guard let request = make(parts[1], try await generation(of: parts[0])) else {
            throw HomeDeviceError.unsupportedCommand
        }
        try await client.send(request, host: parts[0])
    }

    private func update(_ deviceId: String, _ change: (LampDevice) -> LampDevice) throws -> LampDevice {
        guard let lamp = lamps[deviceId] else { throw HomeDeviceError.unsupportedCommand }
        let next = change(lamp)
        lamps[deviceId] = next
        return next
    }
}
