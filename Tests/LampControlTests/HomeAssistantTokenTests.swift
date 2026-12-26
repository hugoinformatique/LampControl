import Network
import XCTest
@testable import LampControl

private final class MemorySecrets: SecretStore {
    private(set) var secrets: [String: String] = [:]

    func readSecret(service: String, account: String) throws -> String { secrets[service + account] ?? "" }
    func saveSecret(_ secret: String, service: String, account: String) throws { secrets[service + account] = secret }
    func deleteSecret(service: String, account: String) throws { secrets[service + account] = nil }
}

/// The access token must only ever reach the address it was typed for.
@MainActor
final class HomeAssistantTokenTests: XCTestCase {
    private let home = "http://ha.invalid:8123"
    private let elsewhere = ["http://other.invalid:8123", "http://ha.invalid:8124", "https://ha.invalid:8123"]

    /// Connected to `home` with the token "old", through the same path as the settings page.
    private func connectedState(_ secrets: MemorySecrets, answer: @escaping (URLRequest) -> StubServer.Answer?) async throws -> AppState {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).json")
        let state = AppState(autostart: false)
        state.homeAssistantSettingsStore = HomeAssistantSettingsStore(keychain: secrets, fileURL: file)
        state.homeAssistantSession = StubServer.session(answer)
        addTeardownBlock { @MainActor in
            state.disconnectHomeAssistant()
            try? FileManager.default.removeItem(at: file)
        }
        await state.connectHomeAssistant(address: home, token: "old")
        XCTAssertTrue(state.hasHomeAssistantToken, state.message)
        XCTAssertFalse(secrets.secrets.isEmpty)
        return state
    }

    private func requests(sentTo address: String) -> [URLRequest] {
        StubServer.requests.filter { HomeAssistantURL.origin(of: $0.url) == HomeAssistantURL.origin(of: URL(string: address)) }
    }

    /// Authorization headers received by an address. The WebSocket handshake has none:
    /// the token follows only when the server asks for it.
    private func tokens(sentTo address: String) -> [String] {
        requests(sentTo: address)
            .filter { $0.url?.path != "/api/websocket" }
            .map { $0.value(forHTTPHeaderField: "Authorization") ?? "none: \($0)" }
    }

    func testNewAddressWithoutTokenErasesTheSavedOneAndAsksAgain() async throws {
        for address in elsewhere {
            let secrets = MemorySecrets()
            let state = try await connectedState(secrets) { _ in (200, Data("[]".utf8)) }
            XCTAssertFalse(state.canReuseHomeAssistantToken(for: address), "the form asks for a token")

            await state.connectHomeAssistant(address: address, token: " ")

            XCTAssertEqual(requests(sentTo: address), [], "nothing may be sent to \(address)")
            XCTAssertTrue(secrets.secrets.isEmpty, "token erased from the Keychain")
            XCTAssertFalse(state.hasHomeAssistantToken)
            XCTAssertEqual(state.errorMessage, HomeAssistantError.missingToken.localizedDescription)
        }
    }

    func testNewAddressOnlyReceivesTheTokenTypedForIt() async throws {
        for address in elsewhere {
            let secrets = MemorySecrets()
            var isUp = true
            let state = try await connectedState(secrets) { _ in isUp ? (200, Data("[]".utf8)) : nil }

            isUp = false
            await state.connectHomeAssistant(address: address, token: "new")
            XCTAssertTrue(secrets.secrets.isEmpty, "the old token is gone even if the new address does not answer")
            XCTAssertFalse(state.hasHomeAssistantToken)

            isUp = true
            await state.connectHomeAssistant(address: address, token: "new")
            XCTAssertTrue(state.hasHomeAssistantToken, state.message)
            XCTAssertEqual(Set(tokens(sentTo: address)), ["Bearer new"])
            XCTAssertEqual(try state.homeAssistantSettingsStore.token(for: XCTUnwrap(URL(string: address))), "new")
        }
    }

    func testSameAddressKeepsTheToken() async throws {
        let secrets = MemorySecrets()
        let state = try await connectedState(secrets) { _ in (200, Data("[]".utf8)) }
        let sameAddress = "HTTP://HA.invalid:8123/lovelace/0"
        XCTAssertTrue(state.canReuseHomeAssistantToken(for: sameAddress))

        await state.connectHomeAssistant(address: sameAddress, token: "")

        XCTAssertTrue(state.hasHomeAssistantToken, state.message)
        XCTAssertFalse(secrets.secrets.isEmpty)
        XCTAssertEqual(Set(tokens(sentTo: home)), ["Bearer old"])
    }

    /// The address is in a plain file: editing it must not redirect the token at next launch.
    func testAddressEditedOutsideTheAppErasesTheToken() throws {
        let secrets = MemorySecrets()
        let store = HomeAssistantSettingsStore(keychain: secrets, fileURL: nil)
        try store.saveToken("old", for: XCTUnwrap(URL(string: "https://ha.invalid")))
        XCTAssertEqual(try store.token(for: XCTUnwrap(URL(string: "https://HA.invalid:443"))), "old", "default port")
        XCTAssertEqual(try store.token(for: XCTUnwrap(URL(string: "https://ha.invalid:8123"))), "")
        XCTAssertTrue(secrets.secrets.isEmpty)
    }

    func testRedirectsStayOnTheSameAddress() {
        func allows(_ from: String, _ to: String) -> Bool { SameOriginRedirects.allows(from: URL(string: from), to: URL(string: to)) }
        XCTAssertTrue(allows("https://ha.local/api/states", "https://ha.local:443/api/states/"))
        XCTAssertFalse(allows("https://ha.local/api/states", "https://evil.example/api/states"))
        XCTAssertFalse(allows("https://ha.local/api/states", "https://ha.local:8443/api/states"))
        XCTAssertFalse(allows("https://ha.local/api/states", "http://ha.local/api/states"))
        XCTAssertFalse(allows("http://ha.local/api/states", "https://ha.local/api/states"))
    }

    /// Real sockets and the session the app uses, for REST and WebSocket.
    func testRedirectToAnotherPortIsNotFollowed() async throws {
        let target = try RawServer(answer: "HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\n[]")
        let targetPort = try await target.start()
        let origin = try RawServer(
            answer: "HTTP/1.1 302 Found\r\nLocation: http://127.0.0.1:\(targetPort)/api/states\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
        )
        let originPort = try await origin.start()
        defer { origin.stop(); target.stop() }

        let client = HomeAssistantClient(baseURL: try XCTUnwrap(URL(string: "http://127.0.0.1:\(originPort)")), token: "old")
        do {
            _ = try await client.states()
            XCTFail("should have thrown")
        } catch {
            XCTAssertEqual(error as? HomeAssistantError, .redirected)
        }

        let socket = HomeAssistantSocket(url: try XCTUnwrap(HomeAssistantURL.webSocket(for: client.baseURL)), token: "old")
        do {
            for try await event in socket.events(for: []) { XCTFail("unexpected \(event)") }
        } catch {}

        XCTAssertGreaterThanOrEqual(origin.connectionCount, 2, "REST then WebSocket")
        XCTAssertEqual(target.connectionCount, 0, "the other port must not be contacted")
    }
}

/// Gives the same HTTP answer to every connection and counts them.
private final class RawServer: @unchecked Sendable {
    private let listener: NWListener
    private let queue = DispatchQueue(label: "raw-server")
    private let answer: Data
    private var connections: [NWConnection] = []

    init(answer: String) throws {
        self.answer = Data(answer.utf8)
        listener = try NWListener(using: .tcp, on: .any)
    }

    var connectionCount: Int { queue.sync { connections.count } }

    func start() async throws -> UInt16 {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            listener.stateUpdateHandler = { [listener] state in
                switch state {
                case .ready: listener.stateUpdateHandler = nil; continuation.resume()
                case .failed(let error): listener.stateUpdateHandler = nil; continuation.resume(throwing: error)
                default: break
                }
            }
            listener.newConnectionHandler = { [weak self] connection in
                guard let self else { return }
                self.connections.append(connection)
                connection.start(queue: self.queue)
                connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { _, _, _, _ in
                    connection.send(content: self.answer, completion: .contentProcessed { _ in connection.cancel() })
                }
            }
            listener.start(queue: queue)
        }
        return listener.port!.rawValue
    }

    func stop() { listener.cancel() }
}
