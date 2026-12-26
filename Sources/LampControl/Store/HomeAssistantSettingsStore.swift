import Foundation

/// Address and entity choice in a JSON file, access token in the Keychain.
final class HomeAssistantSettingsStore {
    private let keychain: any SecretStore
    private let fileURL: URL?
    private let service = "LampControl.HomeAssistant"
    private let account = "long-lived-access-token"

    /// Saved with the address it was typed for, so that it can never go elsewhere,
    /// even if the settings file is changed outside the app.
    private struct SavedToken: Codable {
        let origin: String
        let token: String
    }

    init(keychain: any SecretStore = KeychainStore(), fileURL: URL? = nil) {
        self.keychain = keychain
        self.fileURL = fileURL
    }

    func load() throws -> HomeAssistantSettings {
        guard FileManager.default.fileExists(atPath: settingsURL.path) else { return HomeAssistantSettings() }
        return try JSONDecoder().decode(HomeAssistantSettings.self, from: Data(contentsOf: settingsURL))
    }

    func save(_ settings: HomeAssistantSettings) throws {
        try JSONEncoder().encode(settings).write(to: settingsURL, options: .atomic)
    }

    /// Token typed for this address, or an empty string. A token typed for another
    /// scheme, host or port is erased.
    func token(for baseURL: URL) throws -> String {
        let secret = try keychain.readSecret(service: service, account: account)
        guard !secret.isEmpty else { return "" }
        if let saved = try? JSONDecoder().decode(SavedToken.self, from: Data(secret.utf8)),
           saved.origin == HomeAssistantURL.origin(of: baseURL) {
            return saved.token
        }
        try keychain.deleteSecret(service: service, account: account)
        return ""
    }

    func saveToken(_ token: String, for baseURL: URL) throws {
        guard let origin = HomeAssistantURL.origin(of: baseURL) else { throw HomeAssistantError.invalidURL }
        let secret = try JSONEncoder().encode(SavedToken(origin: origin, token: token))
        try keychain.saveSecret(String(decoding: secret, as: UTF8.self), service: service, account: account)
    }

    func clear() throws {
        try keychain.deleteSecret(service: service, account: account)
        if FileManager.default.fileExists(atPath: settingsURL.path) {
            try FileManager.default.removeItem(at: settingsURL)
        }
    }

    private var settingsURL: URL { fileURL ?? AppSupport.file("homeassistant-settings.json") }
}
