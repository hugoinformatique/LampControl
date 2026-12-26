import Foundation

/// Polar license configuration, read from Info.plist so the sandbox and the
/// production organization can be swapped without touching code.
///
/// Keys:
/// - `LCPolarAPIBase`        https://api.polar.sh (production) or https://sandbox-api.polar.sh
/// - `LCPolarOrganizationID` organization UUID (Settings > Identifiers in Polar)
/// - `LCPolarBenefitID`      UUID of the "License Keys" benefit attached to LampControl Premium
/// - `LCLicenseCheckoutURL`  public checkout link of LampControl Premium
///
/// The app only calls the public customer-portal endpoints: no Polar access
/// token must ever be shipped inside the app.
struct LicenseProviderConfig {
    static let providerName = "Polar"
    static let apiVersion = "2026-10"

    private static func info(_ key: String) -> String? {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: key) as? String else { return nil }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    static var apiBase: String { info("LCPolarAPIBase") ?? "https://api.polar.sh" }
    static var organizationID: String? { info("LCPolarOrganizationID") }
    static var benefitID: String? { info("LCPolarBenefitID") }
    static var checkoutURL: URL? { info("LCLicenseCheckoutURL").flatMap(URL.init(string:)) }
    static var isSandbox: Bool { apiBase.contains("sandbox") }
}

enum LicenseActivationError: LocalizedError {
    case invalidLicenseKey
    case invalidEmail
    case networkError
    case apiError(String)
    case decodingError
    case activationLimitReached
    case notConfigured

    var errorDescription: String? {
        switch self {
        case .invalidLicenseKey:
            return "Clé de licence invalide, désactivée ou expirée."
        case .invalidEmail:
            return "Cette clé n'a pas été achetée avec cet email."
        case .networkError:
            return "Impossible de joindre le serveur de licences. Vérifiez la connexion."
        case .apiError(let message):
            return message
        case .decodingError:
            return "Réponse du serveur de licences illisible."
        case .activationLimitReached:
            return "Cette clé est déjà activée sur le nombre maximal de Mac. Libérez un Mac depuis votre portail client Polar."
        case .notConfigured:
            return "Licences non configurées dans cette version de LampControl."
        }
    }
}

final class LicenseActivationService {
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    // MARK: - Public API

    /// Activates the key on this Mac, then validates it against the
    /// LampControl Premium benefit.
    func activate(licenseKey: String, expectedEmail: String?) async throws -> LicenseState {
        let key = licenseKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw LicenseActivationError.invalidLicenseKey }
        let organizationID = try requireOrganizationID()

        var meta: [String: Any] = [:]
        if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String, !version.isEmpty {
            meta["app_version"] = version
        }
        let label = String((Host.current().localizedName ?? "Mac").prefix(200))

        var body: [String: Any] = [
            "key": key,
            "organization_id": organizationID,
            "label": label.isEmpty ? "Mac" : label
        ]
        if !meta.isEmpty { body["meta"] = meta }

        let (status, json) = try await post("/v1/customer-portal/license-keys/activate", body: body)
        switch status {
        case 200...299:
            break
        case 403:
            let detail = Self.detail(from: json) ?? ""
            if detail.localizedCaseInsensitiveContains("limit") {
                throw LicenseActivationError.activationLimitReached
            }
            throw LicenseActivationError.invalidLicenseKey
        case 404, 422:
            throw LicenseActivationError.invalidLicenseKey
        default:
            throw LicenseActivationError.apiError(Self.detail(from: json) ?? "Erreur \(status) du serveur de licences.")
        }

        guard let activationID = json?["id"] as? String else {
            throw LicenseActivationError.decodingError
        }

        let pending = LicenseState(
            tier: .free, provider: .polar,
            licenseKey: key, instanceID: activationID, instanceName: label,
            customerEmail: nil, productName: nil,
            activatedAt: Date(), validatedAt: nil
        )

        // Validate right away: this checks the benefit (a key from another
        // Polar product cannot unlock LampControl) and returns the buyer email.
        let validated = try await validate(pending)
        guard validated.tier == .premium else {
            try? await deactivate(pending)
            throw LicenseActivationError.invalidLicenseKey
        }

        if let expected = expectedEmail?.trimmingCharacters(in: .whitespacesAndNewlines), !expected.isEmpty,
           let actual = validated.customerEmail,
           expected.caseInsensitiveCompare(actual) != .orderedSame {
            try? await deactivate(pending)
            throw LicenseActivationError.invalidEmail
        }

        return validated
    }

    /// Returns a `.premium` state when Polar accepts the key, a `.free` state
    /// when Polar rejects it (unknown, disabled, revoked, wrong product), and
    /// throws only on network or server errors so the caller can keep the
    /// last known state while offline.
    func validate(_ state: LicenseState) async throws -> LicenseState {
        guard let key = state.licenseKey, !key.isEmpty else {
            return Self.freeState(from: state, keepKey: false)
        }
        let organizationID = try requireOrganizationID()

        var body: [String: Any] = ["key": key, "organization_id": organizationID]
        if let benefitID = LicenseProviderConfig.benefitID { body["benefit_id"] = benefitID }
        if let activationID = state.instanceID, !activationID.isEmpty { body["activation_id"] = activationID }

        let (status, json) = try await post("/v1/customer-portal/license-keys/validate", body: body)
        switch status {
        case 200...299:
            guard let json, (json["status"] as? String) == "granted" else {
                return Self.freeState(from: state, keepKey: true)
            }
            let customer = json["customer"] as? [String: Any]
            return LicenseState(
                tier: .premium,
                provider: .polar,
                licenseKey: key,
                instanceID: state.instanceID,
                instanceName: state.instanceName,
                customerEmail: customer?["email"] as? String ?? state.customerEmail,
                productName: "LampControl Premium",
                activatedAt: state.activatedAt ?? Date(),
                validatedAt: Date()
            )
        case 404, 422:
            // Definitive answer from Polar: no access.
            return Self.freeState(from: state, keepKey: true)
        default:
            throw LicenseActivationError.networkError
        }
    }

    /// Frees this Mac's activation slot.
    func deactivate(_ state: LicenseState) async throws {
        guard let key = state.licenseKey, let activationID = state.instanceID,
              let organizationID = LicenseProviderConfig.organizationID else {
            return
        }
        let body: [String: Any] = [
            "key": key,
            "organization_id": organizationID,
            "activation_id": activationID
        ]
        let (status, json) = try await post("/v1/customer-portal/license-keys/deactivate", body: body)
        switch status {
        case 200...299, 404:
            return // 404: already gone, nothing to free
        default:
            throw LicenseActivationError.apiError(Self.detail(from: json) ?? "Erreur \(status) du serveur de licences.")
        }
    }

    // MARK: - Helpers

    private func requireOrganizationID() throws -> String {
        guard let organizationID = LicenseProviderConfig.organizationID else {
            throw LicenseActivationError.notConfigured
        }
        return organizationID
    }

    private func post(_ path: String, body: [String: Any]) async throws -> (Int, [String: Any]?) {
        guard let url = URL(string: LicenseProviderConfig.apiBase + path) else {
            throw LicenseActivationError.notConfigured
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(LicenseProviderConfig.apiVersion, forHTTPHeaderField: "Polar-Version")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw LicenseActivationError.networkError
        }
        guard let http = response as? HTTPURLResponse else {
            throw LicenseActivationError.networkError
        }
        let json = data.isEmpty ? nil : (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        return (http.statusCode, json)
    }

    private static func detail(from json: [String: Any]?) -> String? {
        if let detail = json?["detail"] as? String { return detail }
        if let list = json?["detail"] as? [[String: Any]] {
            return list.compactMap { $0["msg"] as? String }.joined(separator: " ")
        }
        return nil
    }

    private static func freeState(from state: LicenseState, keepKey: Bool) -> LicenseState {
        LicenseState(
            tier: .free,
            provider: .polar,
            licenseKey: keepKey ? state.licenseKey : nil,
            instanceID: keepKey ? state.instanceID : nil,
            instanceName: keepKey ? state.instanceName : nil,
            customerEmail: state.customerEmail,
            productName: nil,
            activatedAt: nil,
            validatedAt: Date()
        )
    }
}
