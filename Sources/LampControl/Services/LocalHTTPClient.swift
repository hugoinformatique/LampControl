import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

enum LocalDeviceError: LocalizedError, Equatable {
    case unreachable(String)
    case passwordProtected(String)
    case unexpectedAnswer(String)
    case server(String, Int)

    var errorDescription: String? {
        switch self {
        case .unreachable(let host):       return L10n.format("local.error.unreachable", host)
        case .passwordProtected(let host): return L10n.format("local.error.password", host)
        case .unexpectedAnswer(let host):  return L10n.format("local.error.unexpected", host)
        case .server(let host, let code):  return L10n.format("local.error.server", host, code)
        }
    }
}

/// Plain HTTP to a device on the home network, with short timeouts so one
/// unplugged device does not hold up the others.
struct LocalHTTPClient: Sendable {
    var session: URLSession = LocalHTTPClient.sharedSession

    static let sharedSession: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 4
        return URLSession(configuration: configuration)
    }()

    func get(host: String, port: Int? = nil, path: String, query: [String: String] = [:]) async throws -> JSONValue {
        try await send(URLRequest(url: try url(host: host, port: port, path: path, query: query)), host: host)
    }

    func put(host: String, port: Int? = nil, path: String, body: JSONValue) async throws -> JSONValue {
        var request = URLRequest(url: try url(host: host, port: port, path: path))
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)
        return try await send(request, host: host)
    }

    private func url(host: String, port: Int?, path: String, query: [String: String] = [:]) throws -> URL {
        var components = URLComponents()
        components.scheme = "http"
        components.host = host
        components.port = port
        components.path = path
        if !query.isEmpty {
            components.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = components.url else { throw LocalDeviceError.unreachable(host) }
        return url
    }

    private func send(_ request: URLRequest, host: String) async throws -> JSONValue {
        let body: Data
        let response: URLResponse
        do {
            (body, response) = try await session.data(for: request)
        } catch {
            throw LocalDeviceError.unreachable(host)
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 { throw LocalDeviceError.passwordProtected(host) }
        guard (200..<300).contains(status) else { throw LocalDeviceError.server(host, status) }
        guard let json = try? JSONDecoder().decode(JSONValue.self, from: body) else {
            throw LocalDeviceError.unexpectedAnswer(host)
        }
        return json
    }
}
