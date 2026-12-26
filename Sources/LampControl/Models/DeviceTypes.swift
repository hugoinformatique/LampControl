import Foundation

/// What a device is, whatever brand or hub it comes from.
///
/// Lights keep their own richer model (`LampDevice`, with colour, scenes, rooms
/// and groups). Everything else is a `HomeDevice`.
enum DeviceKind: String, Codable, CaseIterable, Hashable, Sendable {
    case light
    case climate
    case cover
    case vacuum
    case plug
    case fan
    case scene
}

struct HomeDevice: Identifiable, Equatable, Sendable {
    let id: String
    var providerID: LightProviderKind
    var nativeID: String
    var name: String
    var online: Bool
    var state: DeviceState

    var kind: DeviceKind { state.kind }
}

enum DeviceState: Equatable, Sendable {
    case plug(PlugState)
    case climate(ClimateState)
    case cover(CoverState)
    case vacuum(VacuumState)
    case fan(FanState)
    case scene(SceneState)

    var kind: DeviceKind {
        switch self {
        case .plug:    return .plug
        case .climate: return .climate
        case .cover:   return .cover
        case .vacuum:  return .vacuum
        case .fan:     return .fan
        case .scene:   return .scene
        }
    }
}

struct PlugState: Equatable, Sendable {
    var isOn: Bool
    /// Instant power draw, when the device measures it.
    var watts: Double?
}

enum HVACMode: String, Codable, CaseIterable, Hashable, Sendable {
    case off
    case heat
    case cool
    case heatCool = "heat_cool"
    case auto
    case dry
    case fanOnly = "fan_only"
}

/// What the unit is doing right now, as opposed to the mode it is set to.
enum HVACActivity: String, Sendable {
    case off, idle, heating, preheating, cooling, drying, defrosting
    case fan
}

struct ClimateState: Equatable, Sendable {
    var mode: HVACMode
    var modes: [HVACMode]
    var activity: HVACActivity?
    var currentTemperature: Double?
    var targetTemperature: Double?
    var targetLow: Double?
    var targetHigh: Double?
    var minTemperature: Double
    var maxTemperature: Double
    var step: Double
    var supportsTarget: Bool
    var supportsRange: Bool

    /// Dual set-point thermostats expose a low and a high bound instead of one target.
    var usesRange: Bool {
        supportsRange && targetTemperature == nil && targetLow != nil && targetHigh != nil
    }

    func clamped(_ value: Double) -> Double {
        let stepped = (value / step).rounded() * step
        return min(maxTemperature, max(minTemperature, stepped))
    }
}

enum CoverMotion: String, Sendable {
    case open, closed, opening, closing, stopped
}

struct CoverState: Equatable, Sendable {
    var motion: CoverMotion
    /// 0 = closed, 100 = fully open.
    var position: Int?
    var canStop: Bool
    var canSetPosition: Bool
    var isGarage: Bool = false
    /// No feedback from the motor: "open" and "closed" are guesses, so both
    /// directions stay available.
    var isAssumed: Bool = false

    var isMoving: Bool { motion == .opening || motion == .closing }
    var isFullyOpen: Bool { motion == .open && (position ?? 100) >= 100 && !isAssumed }
    var isFullyClosed: Bool { motion == .closed && !isAssumed }
}

enum VacuumActivity: String, Sendable {
    case cleaning, docked, paused, idle, returning, error
}

struct VacuumState: Equatable, Sendable {
    var activity: VacuumActivity
    var battery: Int?
    var canStart: Bool
    var canPause: Bool
    var canReturn: Bool
}

struct FanState: Equatable, Sendable {
    var isOn: Bool
    var percentage: Int?
    var percentageStep: Double
    var canSetSpeed: Bool
}

struct SceneState: Equatable, Sendable {
    var isScript: Bool
    var isRunning: Bool
}

/// Everything the UI and the automations can ask of a `HomeDevice`.
/// Codable because automations are saved to disk.
enum DeviceCommand: Codable, Hashable, Sendable {
    case setPower(Bool)
    case setHVACMode(HVACMode)
    case setTargetTemperature(Double)
    case setTargetRange(low: Double, high: Double)
    case openCover
    case closeCover
    case stopCover
    case setCoverPosition(Int)
    case startCleaning
    case pauseCleaning
    case returnToBase
    case setFanSpeed(Int)
    case activate
}

extension HomeDevice {
    /// The state we expect once `command` succeeds. Shown immediately so the UI
    /// answers the click, then replaced by what the device reports.
    func applying(_ command: DeviceCommand) -> HomeDevice {
        var next = self
        switch (state, command) {
        case (.plug(var plug), .setPower(let value)):
            plug.isOn = value
            if !value { plug.watts = plug.watts.map { _ in 0 } }
            next.state = .plug(plug)

        case (.climate(var climate), .setHVACMode(let mode)):
            climate.mode = mode
            climate.activity = nil
            next.state = .climate(climate)
        case (.climate(var climate), .setTargetTemperature(let value)):
            climate.targetTemperature = value
            next.state = .climate(climate)
        case (.climate(var climate), .setTargetRange(let low, let high)):
            climate.targetLow = low
            climate.targetHigh = high
            next.state = .climate(climate)

        case (.cover(var cover), .openCover):
            cover.motion = .opening
            next.state = .cover(cover)
        case (.cover(var cover), .closeCover):
            cover.motion = .closing
            next.state = .cover(cover)
        case (.cover(var cover), .stopCover):
            cover.motion = .stopped
            next.state = .cover(cover)
        case (.cover(var cover), .setCoverPosition(let target)):
            if let position = cover.position, position != target {
                cover.motion = target > position ? .opening : .closing
            }
            next.state = .cover(cover)

        case (.vacuum(var vacuum), .startCleaning):
            vacuum.activity = .cleaning
            next.state = .vacuum(vacuum)
        case (.vacuum(var vacuum), .pauseCleaning):
            vacuum.activity = .paused
            next.state = .vacuum(vacuum)
        case (.vacuum(var vacuum), .returnToBase):
            vacuum.activity = .returning
            next.state = .vacuum(vacuum)

        case (.fan(var fan), .setPower(let value)):
            fan.isOn = value
            next.state = .fan(fan)
        case (.fan(var fan), .setFanSpeed(let percentage)):
            fan.isOn = percentage > 0
            fan.percentage = percentage
            next.state = .fan(fan)

        case (.scene(var scene), .activate):
            scene.isRunning = scene.isScript
            next.state = .scene(scene)

        default:
            break
        }
        return next
    }

    /// Commands that make sense at a fixed time, for the automation editor.
    var automationCommands: [DeviceCommand] {
        switch state {
        case .plug:
            return [.setPower(true), .setPower(false)]
        case .climate(let climate):
            var commands = climate.modes.map(DeviceCommand.setHVACMode)
            if climate.supportsTarget {
                commands.append(.setTargetTemperature(climate.targetTemperature ?? climate.clamped(20)))
            }
            return commands
        case .cover:
            return [.openCover, .closeCover]
        case .vacuum(let vacuum):
            var commands: [DeviceCommand] = []
            if vacuum.canStart { commands.append(.startCleaning) }
            if vacuum.canReturn { commands.append(.returnToBase) }
            return commands
        case .fan:
            return [.setPower(true), .setPower(false)]
        case .scene:
            return [.activate]
        }
    }
}

/// A full refresh from one integration: its lights and everything else.
struct HomeSnapshot: Equatable, Sendable {
    var lamps: [LampDevice] = []
    var devices: [HomeDevice] = []
}

/// An integration that exposes more than lights. Its lights still go through
/// `LightProvider`, so scenes, groups, rooms and shortcuts work on them as is.
protocol HomeProvider: LightProvider {
    func syncHome() async throws -> HomeSnapshot
    func perform(_ command: DeviceCommand, deviceId: String) async throws -> HomeDevice
}

extension HomeProvider {
    func syncLights() async throws -> [LampDevice] {
        try await syncHome().lamps
    }
}

enum HomeDeviceError: LocalizedError, Equatable {
    case unsupportedCommand
    case notFound

    var errorDescription: String? {
        switch self {
        case .unsupportedCommand: return L10n.text("home.error.unsupported")
        case .notFound:           return L10n.text("home.error.not.found")
        }
    }
}
