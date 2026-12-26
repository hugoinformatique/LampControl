import Foundation

/// Translates Home Assistant entities to LampControl models and commands to
/// service calls. Pure, so every device type is covered by tests.
enum HomeAssistantMapper {
    static func kind(of entityID: String) -> DeviceKind? {
        switch HomeAssistantEntity.domain(of: entityID) {
        case "light":           return .light
        case "switch":          return .plug
        case "climate":         return .climate
        case "vacuum":          return .vacuum
        case "cover":           return .cover
        case "fan":             return .fan
        case "scene", "script": return .scene
        default:                return nil
        }
    }

    static func identifier(for entityID: String) -> String {
        "\(LightProviderKind.homeAssistant.rawValue):\(entityID)"
    }

    // MARK: - Lights

    private static let colorModes: Set<String> = ["hs", "xy", "rgb", "rgbw", "rgbww"]

    static func lamp(from entity: HomeAssistantEntity) -> LampDevice? {
        guard entity.domain == "light" else { return nil }
        let attributes = entity.attributes
        let modes = Set((attributes["supported_color_modes"]?.arrayValue ?? []).compactMap(\.stringValue))
        let supportsColor = !modes.isDisjoint(with: colorModes)
        let supportsBrightness = !modes.subtracting(["onoff", "unknown"]).isEmpty

        var temperature: NumericCapability?
        if modes.contains("color_temp") {
            let low = attributes["min_color_temp_kelvin"]?.intValue ?? 2000
            let high = attributes["max_color_temp_kelvin"]?.intValue ?? 6535
            if low < high {
                temperature = NumericCapability(code: "color_temp_kelvin", min: low, max: high, step: 50)
            }
        }

        let brightness = attributes["brightness"]?.doubleValue
        var color: HSVColor?
        if supportsColor, let mode = attributes["color_mode"]?.stringValue, colorModes.contains(mode),
           let hs = attributes["hs_color"]?.arrayValue, hs.count == 2,
           let hue = hs[0].doubleValue, let saturation = hs[1].doubleValue {
            color = HSVColor(
                h: Int(hue.rounded()),
                s: Int((saturation * 10).rounded()),
                v: Int(((brightness ?? 255) / 255 * 1000).rounded())
            )
        }

        return LampDevice(
            id: identifier(for: entity.entityID),
            providerID: .homeAssistant,
            nativeID: entity.entityID,
            name: entity.name,
            online: entity.isAvailable,
            power: entity.state == "on",
            brightness: supportsBrightness ? brightness.map { percent(fromByte: $0) } : nil,
            temperature: attributes["color_temp_kelvin"]?.intValue,
            color: color,
            workMode: nil,
            capabilities: LightCapabilities(
                switchCode: "state",
                brightness: supportsBrightness ? NumericCapability(code: "brightness_pct", min: 1, max: 100, step: 1) : nil,
                temperature: temperature,
                colorCode: supportsColor ? "hs_color" : nil,
                colorValueScale: nil,
                workModeCode: nil
            )
        )
    }

    private static func percent(fromByte value: Double) -> Int {
        value <= 0 ? 0 : max(1, Int((value / 255 * 100).rounded()))
    }

    static func power(_ value: Bool, light entityID: String) -> HomeAssistantServiceCall {
        call("light", value ? "turn_on" : "turn_off", entityID)
    }

    static func brightness(_ percent: Int, light entityID: String) -> HomeAssistantServiceCall {
        call("light", "turn_on", entityID, ["brightness_pct": .number(Double(percent))])
    }

    static func temperature(_ kelvin: Int, light entityID: String) -> HomeAssistantServiceCall {
        call("light", "turn_on", entityID, ["color_temp_kelvin": .number(Double(kelvin))])
    }

    static func color(_ color: HSVColor, light entityID: String) -> HomeAssistantServiceCall {
        call("light", "turn_on", entityID, [
            "hs_color": .array([
                .number(Double(min(360, max(0, color.h)))),
                .number(Double(min(1000, max(0, color.s))) / 10)
            ]),
            "brightness_pct": .number(Double(min(100, max(1, color.v / 10))))
        ])
    }

    // MARK: - Other devices

    /// `battery` comes from the vacuum's own sensor when Home Assistant exposes one.
    static func device(
        from entity: HomeAssistantEntity,
        battery: Int? = nil,
        usesFahrenheit: Bool = false
    ) -> HomeDevice? {
        guard let state = deviceState(from: entity, battery: battery, usesFahrenheit: usesFahrenheit) else { return nil }
        return HomeDevice(
            id: identifier(for: entity.entityID),
            providerID: .homeAssistant,
            nativeID: entity.entityID,
            name: entity.name,
            online: entity.isAvailable,
            state: state
        )
    }

    private static func deviceState(
        from entity: HomeAssistantEntity,
        battery: Int?,
        usesFahrenheit: Bool
    ) -> DeviceState? {
        switch entity.domain {
        case "switch":
            return .plug(PlugState(isOn: entity.state == "on", watts: nil))
        case "climate":
            return .climate(climate(from: entity, usesFahrenheit: usesFahrenheit))
        case "vacuum":
            // VacuumEntityFeature: PAUSE 4, RETURN_HOME 16, START 8192
            return .vacuum(VacuumState(
                activity: VacuumActivity(rawValue: entity.state) ?? .idle,
                battery: battery ?? entity.attributes["battery_level"]?.intValue,
                canStart: entity.hasFeature(8192),
                canPause: entity.hasFeature(4),
                canReturn: entity.hasFeature(16)
            ))
        case "cover":
            return .cover(cover(from: entity))
        case "fan":
            // FanEntityFeature: SET_SPEED 1
            return .fan(FanState(
                isOn: entity.state == "on",
                percentage: entity.attributes["percentage"]?.intValue,
                percentageStep: max(1, entity.attributes["percentage_step"]?.doubleValue ?? 1),
                canSetSpeed: entity.hasFeature(1)
            ))
        case "scene":
            return .scene(SceneState(isScript: false, isRunning: false))
        case "script":
            return .scene(SceneState(isScript: true, isRunning: entity.state == "on"))
        default:
            return nil
        }
    }

    private static func climate(from entity: HomeAssistantEntity, usesFahrenheit: Bool) -> ClimateState {
        let attributes = entity.attributes
        let fahrenheit = attributes["temperature_unit"]?.stringValue.map { $0.contains("F") } ?? usesFahrenheit
        let modes = (attributes["hvac_modes"]?.arrayValue ?? [])
            .compactMap(\.stringValue)
            .compactMap(HVACMode.init(rawValue:))
        // Home Assistant leaves the step out when the integration does not set one.
        let step = attributes["target_temp_step"]?.doubleValue ?? (fahrenheit ? 1 : 0.5)

        return ClimateState(
            mode: HVACMode(rawValue: entity.state) ?? .off,
            modes: modes,
            activity: attributes["hvac_action"]?.stringValue.flatMap(HVACActivity.init(rawValue:)),
            currentTemperature: attributes["current_temperature"]?.doubleValue,
            targetTemperature: attributes["temperature"]?.doubleValue,
            targetLow: attributes["target_temp_low"]?.doubleValue,
            targetHigh: attributes["target_temp_high"]?.doubleValue,
            minTemperature: attributes["min_temp"]?.doubleValue ?? (fahrenheit ? 45 : 7),
            maxTemperature: attributes["max_temp"]?.doubleValue ?? (fahrenheit ? 95 : 35),
            step: step > 0 ? step : 0.5,
            // ClimateEntityFeature: TARGET_TEMPERATURE 1, TARGET_TEMPERATURE_RANGE 2
            supportsTarget: entity.hasFeature(1),
            supportsRange: entity.hasFeature(2)
        )
    }

    private static func cover(from entity: HomeAssistantEntity) -> CoverState {
        // CoverEntityFeature: SET_POSITION 4, STOP 8
        CoverState(
            motion: CoverMotion(rawValue: entity.state) ?? .stopped,
            position: entity.attributes["current_position"]?.intValue,
            canStop: entity.hasFeature(8),
            canSetPosition: entity.hasFeature(4),
            isGarage: ["garage", "gate"].contains(entity.attributes["device_class"]?.stringValue ?? ""),
            isAssumed: entity.attributes["assumed_state"]?.boolValue ?? false
        )
    }

    static func serviceCall(for command: DeviceCommand, entityID: String) -> HomeAssistantServiceCall? {
        let domain = HomeAssistantEntity.domain(of: entityID)
        switch (domain, command) {
        case ("switch", .setPower(let value)), ("fan", .setPower(let value)):
            return call(domain, value ? "turn_on" : "turn_off", entityID)
        case ("climate", .setHVACMode(let mode)):
            return call(domain, "set_hvac_mode", entityID, ["hvac_mode": .string(mode.rawValue)])
        case ("climate", .setTargetTemperature(let value)):
            return call(domain, "set_temperature", entityID, ["temperature": .number(value)])
        case ("climate", .setTargetRange(let low, let high)):
            return call(domain, "set_temperature", entityID, [
                "target_temp_low": .number(low), "target_temp_high": .number(high)
            ])
        case ("cover", .openCover):  return call(domain, "open_cover", entityID)
        case ("cover", .closeCover): return call(domain, "close_cover", entityID)
        case ("cover", .stopCover):  return call(domain, "stop_cover", entityID)
        case ("cover", .setCoverPosition(let position)):
            return call(domain, "set_cover_position", entityID, ["position": .number(Double(min(100, max(0, position))))])
        case ("vacuum", .startCleaning): return call(domain, "start", entityID)
        case ("vacuum", .pauseCleaning): return call(domain, "pause", entityID)
        case ("vacuum", .returnToBase):  return call(domain, "return_to_base", entityID)
        case ("fan", .setFanSpeed(let percentage)):
            return call(domain, "set_percentage", entityID, ["percentage": .number(Double(min(100, max(0, percentage))))])
        case ("scene", .activate), ("script", .activate):
            return call(domain, "turn_on", entityID)
        default:
            return nil
        }
    }

    private static func call(
        _ domain: String,
        _ service: String,
        _ entityID: String,
        _ data: [String: JSONValue] = [:]
    ) -> HomeAssistantServiceCall {
        var data = data
        data["entity_id"] = .string(entityID)
        return HomeAssistantServiceCall(domain: domain, service: service, data: data)
    }
}
