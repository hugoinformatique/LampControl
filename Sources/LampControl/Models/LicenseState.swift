import Foundation

enum LicenseTier: String, Codable {
    case free
    case earlyAccess
    case premium

    var title: String {
        switch self {
        case .free:        return L10n.licenseFree
        case .earlyAccess: return L10n.licenseEarlyAccess
        case .premium:     return L10n.licensePremium
        }
    }
}

enum LicenseProvider: String, Codable {
    case polar
    /// Legacy provider (test-mode only, never sold). Kept so old license.json
    /// files still decode; such keys fail Polar validation and fall back to Free.
    case lemonSqueezy

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = (try? container.decode(String.self))?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch raw {
        case "lemonsqueezy", "lemon_squeezy", "lemon squeezy":
            self = .lemonSqueezy
        default:
            self = .polar
        }
    }

    var title: String {
        switch self {
        case .polar:        return "Polar"
        case .lemonSqueezy: return "Lemon Squeezy"
        }
    }
}

struct LicenseEntitlements: Codable, Equatable {
    var maxLamps: Int?
    var canUseGroups: Bool
    var canUseCustomScenes: Bool
    var canUseScenePresets: Bool
    var canUseAutomations: Bool
    var canUseAdaptiveLighting: Bool
    var canUseRooms: Bool
    var canUseFocusMappings: Bool
    /// Home Assistant entities shown at once, lights included. nil = no limit.
    var maxHomeAssistantEntities: Int?

    /// Proposal, to be confirmed before 2.0 ships: enough to try Home Assistant
    /// for real (one climate, one cover, one vacuum), not to run a house.
    static let freeHomeAssistantEntities = 3

    static let free = LicenseEntitlements(
        maxLamps: 2,
        canUseGroups: false,
        canUseCustomScenes: false,
        canUseScenePresets: true,
        canUseAutomations: false,
        canUseAdaptiveLighting: false,
        canUseRooms: false,
        canUseFocusMappings: false,
        maxHomeAssistantEntities: freeHomeAssistantEntities
    )

    static let premium = LicenseEntitlements(
        maxLamps: nil,
        canUseGroups: true,
        canUseCustomScenes: true,
        canUseScenePresets: true,
        canUseAutomations: true,
        canUseAdaptiveLighting: true,
        canUseRooms: true,
        canUseFocusMappings: true,
        maxHomeAssistantEntities: nil
    )
}

struct LicenseState: Codable, Equatable {
    var tier: LicenseTier
    var provider: LicenseProvider
    var licenseKey: String?
    var instanceID: String?
    var instanceName: String?
    var customerEmail: String?
    var productName: String?
    var activatedAt: Date?
    var validatedAt: Date?

    init(
        tier: LicenseTier,
        provider: LicenseProvider,
        licenseKey: String?,
        instanceID: String?,
        instanceName: String?,
        customerEmail: String?,
        productName: String?,
        activatedAt: Date?,
        validatedAt: Date?
    ) {
        self.tier = tier
        self.provider = provider
        self.licenseKey = licenseKey
        self.instanceID = instanceID
        self.instanceName = instanceName
        self.customerEmail = customerEmail
        self.productName = productName
        self.activatedAt = activatedAt
        self.validatedAt = validatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        tier = try container.decodeIfPresent(LicenseTier.self, forKey: .tier) ?? .free
        provider = try container.decodeIfPresent(LicenseProvider.self, forKey: .provider) ?? .polar
        licenseKey = try container.decodeIfPresent(String.self, forKey: .licenseKey)
        instanceID = try container.decodeIfPresent(String.self, forKey: .instanceID)
        instanceName = try container.decodeIfPresent(String.self, forKey: .instanceName)
        customerEmail = try container.decodeIfPresent(String.self, forKey: .customerEmail)
        productName = try container.decodeIfPresent(String.self, forKey: .productName)
        activatedAt = try container.decodeIfPresent(Date.self, forKey: .activatedAt)
        validatedAt = try container.decodeIfPresent(Date.self, forKey: .validatedAt)
    }

    static let earlyAccess = LicenseState(
        tier: .earlyAccess, provider: .polar,
        licenseKey: nil, instanceID: nil, instanceName: nil,
        customerEmail: nil, productName: nil,
        activatedAt: Date(), validatedAt: nil
    )

    static let free = LicenseState(
        tier: .free, provider: .polar,
        licenseKey: nil, instanceID: nil, instanceName: nil,
        customerEmail: nil, productName: nil,
        activatedAt: nil, validatedAt: nil
    )

    /// Early Access (every Premium feature free during the beta) ends with
    /// paid Premium. Flip to `true` only to reopen a free beta period.
    static let earlyAccessEnabled = false

    var isPremiumEnabled: Bool {
        tier == .premium || (tier == .earlyAccess && Self.earlyAccessEnabled)
    }

    var entitlements: LicenseEntitlements { isPremiumEnabled ? .premium : .free }

    var statusText: String {
        switch tier {
        case .free:        return L10n.licenseStatusFree
        case .earlyAccess: return Self.earlyAccessEnabled ? L10n.licenseStatusEarlyAccess : L10n.licenseStatusFree
        case .premium:     return L10n.licenseStatusPremium
        }
    }

    var maskedLicenseKey: String {
        guard let licenseKey, licenseKey.count > 8 else { return L10n.licenseNone }
        return "\(licenseKey.prefix(4))...\(licenseKey.suffix(4))"
    }
}
