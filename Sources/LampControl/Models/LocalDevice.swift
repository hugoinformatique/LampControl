import Foundation

/// A device reached directly at its address on the local network.
struct LocalDevice: Identifiable, Codable, Equatable, Sendable {
    var id = UUID()
    var name: String
    var host: String
}

struct LocalDeviceSettings: Codable, Equatable, Sendable {
    var devices: [LocalDevice] = []

    var isConfigured: Bool { !devices.isEmpty }
}

enum LocalHost {
    /// Keeps the host from whatever was pasted ("http://192.168.1.20/", "shelly.local:80").
    static func normalize(_ raw: String) -> String? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let scheme = text.range(of: "://") { text = String(text[scheme.upperBound...]) }
        text = String(text.prefix { $0 != "/" && $0 != ":" && $0 != "?" })
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-_")
        guard !text.isEmpty, text.unicodeScalars.allSatisfy(allowed.contains) else { return nil }
        return text
    }
}
