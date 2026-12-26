import AppKit
import Foundation

extension L10n {
    static func text(_ key: String) -> String {
        NSLocalizedString(key, comment: "")
    }

    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: NSLocalizedString(key, comment: ""), locale: .current, arguments: arguments)
    }

    static func percent(_ value: Int) -> String { format("percent", value) }

    /// "21,5°": the unit is the one set in the user's own system, so it goes without saying.
    static func temperature(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1))) + "°"
    }
}

/// Picks the first SF Symbol the running macOS knows: some only exist since
/// macOS 14 while the app supports macOS 13.
enum Symbol {
    static func first(_ names: String...) -> String {
        names.first { NSImage(systemSymbolName: $0, accessibilityDescription: nil) != nil } ?? names[names.count - 1]
    }

    static let vacuum = first("robotic.vacuum.fill", "circle.circle.fill")
}

extension DeviceKind {
    var title: String {
        switch self {
        case .light:   return L10n.text("kind.light")
        case .climate: return L10n.text("kind.climate")
        case .cover:   return L10n.text("kind.cover")
        case .vacuum:  return L10n.text("kind.vacuum")
        case .plug:    return L10n.text("kind.plug")
        case .fan:     return L10n.text("kind.fan")
        case .scene:   return L10n.text("kind.scene")
        }
    }

    var icon: String {
        switch self {
        case .light:   return "lightbulb.fill"
        case .climate: return "thermometer.medium"
        case .cover:   return "blinds.horizontal.closed"
        case .vacuum:  return Symbol.vacuum
        case .plug:    return "powerplug.fill"
        case .fan:     return "fan.fill"
        case .scene:   return "play.circle.fill"
        }
    }
}

extension HVACMode {
    var title: String {
        switch self {
        case .off:      return L10n.text("hvac.off")
        case .heat:     return L10n.text("hvac.heat")
        case .cool:     return L10n.text("hvac.cool")
        case .heatCool: return L10n.text("hvac.heat.cool")
        case .auto:     return L10n.text("hvac.auto")
        case .dry:      return L10n.text("hvac.dry")
        case .fanOnly:  return L10n.text("hvac.fan")
        }
    }

    var icon: String {
        switch self {
        case .off:      return "power"
        case .heat:     return "flame.fill"
        case .cool:     return "snowflake"
        case .heatCool: return "thermometer.medium"
        case .auto:     return "a.circle"
        case .dry:      return "drop.fill"
        case .fanOnly:  return "fan.fill"
        }
    }
}

extension DeviceCommand {
    var title: String {
        switch self {
        case .setPower(let value):              return L10n.text(value ? "command.on" : "command.off")
        case .setHVACMode(let mode):            return mode.title
        case .setTargetTemperature(let value):  return L10n.temperature(value)
        case .setTargetRange(let low, let high): return "\(L10n.temperature(low)) / \(L10n.temperature(high))"
        case .openCover:                        return L10n.text("command.open")
        case .closeCover:                       return L10n.text("command.close")
        case .stopCover:                        return L10n.text("command.stop")
        case .setCoverPosition(let value), .setFanSpeed(let value): return L10n.percent(value)
        case .startCleaning:                    return L10n.text("command.clean")
        case .pauseCleaning:                    return L10n.text("command.pause")
        case .returnToBase:                     return L10n.text("command.dock")
        case .activate:                         return L10n.text("command.run")
        }
    }

    var icon: String {
        switch self {
        case .setPower:                         return "power"
        case .setHVACMode(let mode):            return mode.icon
        case .setTargetTemperature, .setTargetRange: return "thermometer.medium"
        case .openCover:                        return "arrow.up"
        case .closeCover:                       return "arrow.down"
        case .stopCover:                        return "stop.fill"
        case .setCoverPosition:                 return "blinds.horizontal.closed"
        case .startCleaning:                    return "play.fill"
        case .pauseCleaning:                    return "pause.fill"
        case .returnToBase:                     return "house.fill"
        case .setFanSpeed:                      return "fan.fill"
        case .activate:                         return "play.fill"
        }
    }
}

extension HomeDevice {
    /// Second line of the row: what the device is doing, in plain words.
    var statusText: String {
        guard online else { return L10n.statusOffline }
        switch state {
        case .plug(let plug):
            let power = L10n.text(plug.isOn ? "status.on" : "status.off")
            guard plug.isOn, let watts = plug.watts else { return power }
            return "\(power), \(Int(watts.rounded())) W"

        case .climate(let climate):
            let doing = climate.activityText
            guard let current = climate.currentTemperature else { return doing }
            return "\(doing), \(L10n.format("status.room", L10n.temperature(current)))"

        case .cover(let cover):
            let motion = L10n.text("cover.\(cover.motion.rawValue)")
            guard !cover.isMoving, cover.motion != .closed, let position = cover.position, position < 100 else { return motion }
            return L10n.format("cover.open.at", position)

        case .vacuum(let vacuum):
            let activity = L10n.text("vacuum.\(vacuum.activity.rawValue)")
            guard let battery = vacuum.battery else { return activity }
            return "\(activity), \(L10n.format("status.battery", battery))"

        case .fan(let fan):
            guard fan.isOn else { return L10n.text("status.off") }
            return fan.percentage.map { "\(L10n.text("status.on")), \(L10n.percent($0))" } ?? L10n.text("status.on")

        case .scene(let scene):
            return L10n.text(scene.isRunning ? "status.running" : (scene.isScript ? "scene.script" : "scene.scene"))
        }
    }

    var icon: String {
        switch state {
        case .climate(let climate): return climate.icon
        case .cover(let cover):
            if cover.isGarage { return cover.isFullyClosed ? "door.garage.closed" : "door.garage.open" }
            return cover.isFullyClosed ? "blinds.horizontal.closed" : "blinds.horizontal.open"
        default: return kind.icon
        }
    }

    /// Whether the row should look "on".
    var isActive: Bool {
        guard online else { return false }
        switch state {
        case .plug(let plug):       return plug.isOn
        case .climate(let climate): return climate.mode != .off
        case .cover(let cover):     return cover.isMoving
        case .vacuum(let vacuum):   return vacuum.activity == .cleaning || vacuum.activity == .returning
        case .fan(let fan):         return fan.isOn
        case .scene(let scene):     return scene.isRunning
        }
    }
}

extension ClimateState {
    var activityText: String {
        guard mode != .off else { return L10n.text("hvac.off") }
        switch activity {
        case .heating, .preheating: return L10n.text("activity.heating")
        case .cooling:              return L10n.text("activity.cooling")
        case .drying:               return L10n.text("activity.drying")
        case .defrosting:           return L10n.text("activity.defrosting")
        case .fan, .idle, .off, nil: return mode.title
        }
    }

    var icon: String {
        switch activity {
        case .heating, .preheating: return "flame.fill"
        case .cooling:              return "snowflake"
        default:                    return mode == .off ? "thermometer.medium" : mode.icon
        }
    }
}

extension HomeAssistantStatus {
    var title: String {
        switch self {
        case .disconnected:           return L10n.text("ha.status.disconnected")
        case .connecting:             return L10n.text("ha.status.connecting")
        case .live:                   return L10n.text("ha.status.live")
        case .polling:                return L10n.text("ha.status.polling")
        case .unreachable(let reason): return reason
        case .unauthorized:           return L10n.text("ha.error.unauthorized")
        }
    }
}
