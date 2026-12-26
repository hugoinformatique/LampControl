import Foundation

enum HomeUpdate: Equatable, Sendable {
    case lamp(LampDevice)
    case device(HomeDevice)
}

/// Holds the last known state of the selected entities, whether it came from
/// REST or from the WebSocket.
actor HomeAssistantProvider: HomeProvider {
    nonisolated let kind: LightProviderKind = .homeAssistant
    nonisolated let displayName = LightProviderKind.homeAssistant.title
    nonisolated let entityIDs: Set<String>

    private let client: HomeAssistantClient
    private var lamps: [String: LampDevice] = [:]
    private var devices: [String: HomeDevice] = [:]
    private var batterySensors: [String: String] = [:]
    private var batteryLevels: [String: Int] = [:]
    private var usesFahrenheit: Bool?

    init(client: HomeAssistantClient, entityIDs: [String]) {
        self.client = client
        self.entityIDs = Set(entityIDs)
    }

    func syncHome() async throws -> HomeSnapshot {
        guard !entityIDs.isEmpty else { return HomeSnapshot() }
        if usesFahrenheit == nil {
            usesFahrenheit = try await client.configuration().unitSystem?.temperature?.contains("F") ?? false
        }
        let states = try await client.states()
        let byID = Dictionary(states.map { ($0.entityID, $0) }, uniquingKeysWith: { _, last in last })

        for (vacuum, sensor) in batterySensors {
            batteryLevels[vacuum] = byID[sensor].flatMap(Self.batteryLevel)
        }
        for id in entityIDs {
            if let entity = byID[id] {
                store(entity)
            } else {
                lamps[id] = nil
                devices[id] = nil
            }
        }
        return HomeSnapshot(lamps: Array(lamps.values), devices: Array(devices.values))
    }

    func setBatterySensors(_ sensors: [String: String]) {
        batterySensors = sensors
    }

    /// Applies a pushed change. Returns what the UI should replace, if anything.
    func apply(_ entity: HomeAssistantEntity) -> HomeUpdate? {
        if entityIDs.contains(entity.entityID) {
            return store(entity)
        }
        guard let vacuum = batterySensors.first(where: { $0.value == entity.entityID })?.key else { return nil }
        batteryLevels[vacuum] = Self.batteryLevel(entity)
        guard var device = devices[vacuum], case .vacuum(var state) = device.state else { return nil }
        state.battery = batteryLevels[vacuum]
        device.state = .vacuum(state)
        devices[vacuum] = device
        return .device(device)
    }

    func markRemoved(_ entityID: String) -> HomeUpdate? {
        if var lamp = lamps[entityID] {
            lamp.online = false
            lamps[entityID] = lamp
            return .lamp(lamp)
        }
        if var device = devices[entityID] {
            device.online = false
            devices[entityID] = device
            return .device(device)
        }
        return nil
    }

    // MARK: - LightProvider

    func setPower(deviceId: String, value: Bool) async throws -> LampDevice {
        try await run(HomeAssistantMapper.power(value, light: deviceId), on: deviceId) { $0.withPower(value) }
    }

    func setBrightness(deviceId: String, value: Int) async throws -> LampDevice {
        let percent = min(100, max(1, value))
        return try await run(HomeAssistantMapper.brightness(percent, light: deviceId), on: deviceId) {
            $0.withPower(true).withBrightness(percent)
        }
    }

    func setTemperature(deviceId: String, value: Int) async throws -> LampDevice {
        let range = lamps[deviceId]?.capabilities.temperature
        let kelvin = min(range?.max ?? 6500, max(range?.min ?? 2000, value))
        return try await run(HomeAssistantMapper.temperature(kelvin, light: deviceId), on: deviceId) {
            $0.withTemperature(kelvin)
        }
    }

    func setColor(deviceId: String, color: HSVColor) async throws -> LampDevice {
        try await run(HomeAssistantMapper.color(color, light: deviceId), on: deviceId) { $0.withColor(color) }
    }

    private func run(
        _ call: HomeAssistantServiceCall,
        on entityID: String,
        expecting change: (LampDevice) -> LampDevice
    ) async throws -> LampDevice {
        guard let lamp = lamps[entityID] else { throw HomeDeviceError.unsupportedCommand }
        let changed = try await client.call(call)
        // Home Assistant lists what changed during the call; slow devices answer
        // later, through the WebSocket.
        if let entity = changed.first(where: { $0.entityID == entityID }), case .lamp(let updated) = store(entity) {
            return updated
        }
        let expected = change(lamps[entityID] ?? lamp)
        lamps[entityID] = expected
        return expected
    }

    // MARK: - HomeProvider

    func perform(_ command: DeviceCommand, deviceId: String) async throws -> HomeDevice {
        guard let device = devices[deviceId],
              let call = HomeAssistantMapper.serviceCall(for: command, entityID: deviceId) else {
            throw HomeDeviceError.unsupportedCommand
        }
        let changed = try await client.call(call)
        if let entity = changed.first(where: { $0.entityID == deviceId }), case .device(let updated) = store(entity) {
            return updated
        }
        let expected = (devices[deviceId] ?? device).applying(command)
        devices[deviceId] = expected
        return expected
    }

    // MARK: - Private

    @discardableResult
    private func store(_ entity: HomeAssistantEntity) -> HomeUpdate? {
        let id = entity.entityID
        if var lamp = HomeAssistantMapper.lamp(from: entity) {
            // Home Assistant drops these attributes when a light is off. Keep the
            // last values so the row does not jump to 1 %.
            if !lamp.power, let previous = lamps[id] {
                lamp.brightness = lamp.brightness ?? previous.brightness
                lamp.temperature = lamp.temperature ?? previous.temperature
                lamp.color = lamp.color ?? previous.color
            }
            lamps[id] = lamp
            return .lamp(lamp)
        }
        guard let device = HomeAssistantMapper.device(
            from: entity,
            battery: batteryLevels[id],
            usesFahrenheit: usesFahrenheit ?? false
        ) else { return nil }
        devices[id] = device
        return .device(device)
    }

    private static func batteryLevel(_ sensor: HomeAssistantEntity) -> Int? {
        Double(sensor.state).map { min(100, max(0, Int($0.rounded()))) }
    }
}
