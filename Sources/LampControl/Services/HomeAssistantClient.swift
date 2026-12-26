import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Home Assistant REST API. https://contributors.home-assistant.io/core/internals/rest-api/
struct HomeAssistantClient: Sendable {
    let baseURL: URL
    let token: String
    let session: URLSession

    init(baseURL: URL, token: String, session: URLSession = HomeAssistantClient.sharedSession) {
        self.baseURL = baseURL
        self.token = token
        self.session = session
    }

    /// Shared because a session with a delegate stays alive until invalidated.
    static let sharedSession: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 10
        return URLSession(configuration: configuration, delegate: SameOriginRedirects(), delegateQueue: nil)
    }()

    func configuration() async throws -> HomeAssistantConfiguration {
        try decode(HomeAssistantConfiguration.self, from: await data(for: request("api/config")))
    }

    func states() async throws -> [HomeAssistantEntity] {
        try decode([HomeAssistantEntity].self, from: await data(for: request("api/states")))
    }

    /// Returns the entities that changed while the service ran.
    @discardableResult
    func call(_ service: HomeAssistantServiceCall) async throws -> [HomeAssistantEntity] {
        var request = request("api/services/\(service.domain)/\(service.service)")
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(service.data)
        let body = try await data(for: request)
        return (try? JSONDecoder().decode([HomeAssistantEntity].self, from: body)) ?? []
    }

    private func request(_ path: String) -> URLRequest {
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    private func data(for request: URLRequest) async throws -> Data {
        let body: Data
        let response: URLResponse
        do {
            (body, response) = try await session.data(for: request)
        } catch let error as URLError {
            throw Self.map(error)
        }

        guard let http = response as? HTTPURLResponse else { throw HomeAssistantError.notHomeAssistant }
        switch http.statusCode {
        case 200..<300:
            return body
        case 300..<400:
            throw HomeAssistantError.redirected
        case 401:
            throw HomeAssistantError.unauthorized
        case 403:
            throw HomeAssistantError.banned
        case 404:
            throw HomeAssistantError.notHomeAssistant
        case 400:
            let reason = (try? JSONDecoder().decode(JSONValue.self, from: body))?["message"]?.stringValue
            throw reason.map(HomeAssistantError.rejected) ?? HomeAssistantError.server(400)
        default:
            throw HomeAssistantError.server(http.statusCode)
        }
    }

    private func decode<Value: Decodable>(_ type: Value.Type, from data: Data) throws -> Value {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            // A login page or another web server answers 200 with HTML.
            throw HomeAssistantError.notHomeAssistant
        }
    }

    static func map(_ error: URLError) -> Error {
        switch error.code {
        case .cancelled:
            return CancellationError()
        case .appTransportSecurityRequiresSecureConnection:
            return HomeAssistantError.insecureConnectionBlocked
        case .serverCertificateUntrusted, .serverCertificateHasBadDate, .serverCertificateHasUnknownRoot,
             .serverCertificateNotYetValid, .secureConnectionFailed:
            return HomeAssistantError.untrustedCertificate
        default:
            return HomeAssistantError.unreachable
        }
    }
}

/// The access token opens the whole house: never let a redirect carry a request
/// to another host.
final class SameOriginRedirects: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
        completionHandler(Self.allows(from: task.originalRequest?.url, to: request.url) ? request : nil)
    }

    /// http to https on the same host is refused too: it is another address, and
    /// the token was not typed for it. WebSocket redirects are never followed.
    static func allows(from origin: URL?, to destination: URL?) -> Bool {
        guard let origin = HomeAssistantURL.origin(of: origin) else { return false }
        return origin == HomeAssistantURL.origin(of: destination)
    }
}
