import Foundation

enum AppSupport {
    static func file(_ name: String) -> URL {
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("LampControl", isDirectory: true)
        if !FileManager.default.fileExists(atPath: directory.path) {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        return directory.appendingPathComponent(name)
    }
}

/// Address list of a brand reached over the local network (Elgato, Shelly).
final class LocalDeviceSettingsStore {
    private let fileName: String

    init(fileName: String) {
        self.fileName = fileName
    }

    func load() throws -> LocalDeviceSettings {
        let url = AppSupport.file(fileName)
        guard FileManager.default.fileExists(atPath: url.path) else { return LocalDeviceSettings() }
        return try JSONDecoder().decode(LocalDeviceSettings.self, from: Data(contentsOf: url))
    }

    func save(_ settings: LocalDeviceSettings) throws {
        try JSONEncoder().encode(settings).write(to: AppSupport.file(fileName), options: .atomic)
    }
}
