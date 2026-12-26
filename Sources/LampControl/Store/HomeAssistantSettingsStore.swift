import Foundation

/// Address and entity choice in a JSON file, access token in the Keychain.
final class HomeAssistantSettingsStore {
    private let keychain = KeychainStore()
    private let service = "LampControl.HomeAssistant"
    private let account = "long-lived-access-token"

    func load() throws -> HomeAssistantSettings {
        guard FileManager.default.fileExists(atPath: settingsURL.path) else { return HomeAssistantSettings() }
        return try JSONDecoder().decode(HomeAssistantSettings.self, from: Data(contentsOf: settingsURL))
    }

    func save(_ settings: HomeAssistantSettings) throws {
        try JSONEncoder().encode(settings).write(to: settingsURL, options: .atomic)
    }

    func token() throws -> String {
        try keychain.readSecret(service: service, account: account)
    }

    func saveToken(_ token: String) throws {
        try keychain.saveSecret(token, service: service, account: account)
    }

    func clear() throws {
        try keychain.deleteSecret(service: service, account: account)
        if FileManager.default.fileExists(atPath: settingsURL.path) {
            try FileManager.default.removeItem(at: settingsURL)
        }
    }

    private var settingsURL: URL { AppSupport.file("homeassistant-settings.json") }
}
