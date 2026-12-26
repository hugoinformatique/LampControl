import Foundation

struct HomeAssistantSettings: Codable, Equatable, Sendable {
    /// Origin only (scheme, host, port). The token lives in the Keychain.
    var baseURL: String = ""
    /// Entities shown in LampControl, in the order they were picked.
    var selectedEntityIDs: [String] = []

    var isConfigured: Bool { !baseURL.isEmpty }
}

enum HomeAssistantStatus: Equatable, Sendable {
    case disconnected
    case connecting
    /// WebSocket up: changes arrive instantly.
    case live
    /// REST answers but the WebSocket does not (reverse proxy without upgrade…).
    case polling
    case unreachable(String)
    case unauthorized
}

enum HomeAssistantError: LocalizedError, Equatable {
    case invalidURL
    case missingToken
    case unauthorized
    case banned
    case notHomeAssistant
    case redirected
    case unreachable
    case untrustedCertificate
    case insecureConnectionBlocked
    case server(Int)
    /// Home Assistant refused a command and said why.
    case rejected(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:                return L10n.text("ha.error.url")
        case .missingToken:              return L10n.text("ha.error.token.missing")
        case .unauthorized:              return L10n.text("ha.error.unauthorized")
        case .banned:                    return L10n.text("ha.error.banned")
        case .notHomeAssistant:          return L10n.text("ha.error.not.ha")
        case .redirected:                return L10n.text("ha.error.redirected")
        case .unreachable:               return L10n.text("ha.error.unreachable")
        case .untrustedCertificate:      return L10n.text("ha.error.certificate")
        case .insecureConnectionBlocked: return L10n.text("ha.error.insecure")
        case .server(let status):        return L10n.format("ha.error.server", status)
        case .rejected(let reason):      return L10n.format("ha.error.rejected", reason)
        }
    }
}

/// One entry of `/api/states`, also carried by `state_changed` events.
struct HomeAssistantEntity: Decodable, Equatable, Sendable {
    let entityID: String
    var state: String
    var attributes: [String: JSONValue]

    enum CodingKeys: String, CodingKey {
        case entityID = "entity_id"
        case state
        case attributes
    }

    init(entityID: String, state: String, attributes: [String: JSONValue] = [:]) {
        self.entityID = entityID
        self.state = state
        self.attributes = attributes
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        entityID = try container.decode(String.self, forKey: .entityID)
        state = try container.decode(String.self, forKey: .state)
        attributes = try container.decodeIfPresent([String: JSONValue].self, forKey: .attributes) ?? [:]
    }

    var domain: String { Self.domain(of: entityID) }

    static func domain(of entityID: String) -> String {
        String(entityID.prefix { $0 != "." })
    }

    var name: String {
        if let name = attributes["friendly_name"]?.stringValue, !name.isEmpty { return name }
        return Self.fallbackName(for: entityID)
    }

    static func fallbackName(for entityID: String) -> String {
        entityID.drop { $0 != "." }.dropFirst().replacingOccurrences(of: "_", with: " ").capitalized
    }

    var isAvailable: Bool { state != "unavailable" }

    func hasFeature(_ bit: Int) -> Bool {
        (attributes["supported_features"]?.intValue ?? 0) & bit != 0
    }
}

struct HomeAssistantConfiguration: Decodable, Sendable {
    struct UnitSystem: Decodable, Sendable {
        let temperature: String?
    }

    let version: String?
    let unitSystem: UnitSystem?

    enum CodingKeys: String, CodingKey {
        case version
        case unitSystem = "unit_system"
    }
}

struct HomeAssistantServiceCall: Equatable, Sendable {
    let domain: String
    let service: String
    var data: [String: JSONValue]
}

/// A selectable entity in the settings.
struct HomeAssistantCatalogEntry: Identifiable, Equatable, Sendable {
    let id: String
    let kind: DeviceKind
    let name: String
    /// Picked earlier but Home Assistant no longer lists it.
    var isMissing: Bool = false
}

enum HomeAssistantURL {
    /// Turns what people paste ("homeassistant.local:8123", a dashboard link…)
    /// into the instance origin. Home Assistant does not support sub-paths, so
    /// the path can go.
    static func normalize(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(where: \.isWhitespace) else { return nil }

        let candidate: String
        if trimmed.contains("://") {
            candidate = trimmed
        } else {
            let host = String(trimmed.prefix { $0 != ":" && $0 != "/" })
            candidate = (isLocalHost(host) ? "http://" : "https://") + trimmed
        }

        guard let parsed = URLComponents(string: candidate),
              let scheme = parsed.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = parsed.host, !host.isEmpty,
              parsed.user == nil, parsed.password == nil else { return nil }

        var origin = URLComponents()
        origin.scheme = scheme
        origin.host = host
        origin.port = parsed.port
        return origin.url
    }

    /// Scheme, host and port, default port included. Two addresses with the same
    /// origin are the same server; anything else needs its own token.
    static func origin(of url: URL?) -> String? {
        guard let url, let scheme = url.scheme?.lowercased(), let host = url.host?.lowercased(), !host.isEmpty,
              let defaultPort = ["http": 80, "https": 443][scheme] else { return nil }
        return "\(scheme)://\(host):\(url.port ?? defaultPort)"
    }

    static func webSocket(for baseURL: URL) -> URL? {
        var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)
        components?.scheme = baseURL.scheme?.lowercased() == "https" ? "wss" : "ws"
        components?.path = "/api/websocket"
        return components?.url
    }

    /// Hosts that are normally served over plain HTTP on the home network.
    static func isLocalHost(_ host: String) -> Bool {
        let lowered = host.lowercased()
        if lowered.hasSuffix(".local") || !lowered.contains(".") { return true }
        let octets = lowered.split(separator: ".", omittingEmptySubsequences: false)
        return octets.count == 4 && octets.allSatisfy { UInt8($0) != nil }
    }
}
