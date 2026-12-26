import Foundation

final class LicenseStore {
    func load() throws -> LicenseState {
        guard FileManager.default.fileExists(atPath: licenseURL.path) else {
            let state = LicenseState.free
            try save(state)
            return state
        }

        let data = try Data(contentsOf: licenseURL)
        let state = try JSONDecoder().decode(LicenseState.self, from: data)
        // Early Access is over: beta installs move to Free (Premium needs a key).
        if state.tier == .earlyAccess && !LicenseState.earlyAccessEnabled {
            try? save(.free)
            return .free
        }
        return state
    }

    func save(_ state: LicenseState) throws {
        let data = try JSONEncoder().encode(state)
        try data.write(to: licenseURL, options: .atomic)
    }

    private var licenseURL: URL {
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("LampControl", isDirectory: true)

        if !FileManager.default.fileExists(atPath: directory.path) {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }

        return directory.appendingPathComponent("license.json")
    }
}
