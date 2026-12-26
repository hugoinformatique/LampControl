import Network
import XCTest
@testable import LampControl

/// Speaks the Home Assistant WebSocket protocol, with frames copied from a real
/// 2026.12.3 instance.
private final class FakeHomeAssistant: @unchecked Sendable {
    private let listener: NWListener
    private let queue = DispatchQueue(label: "fake-ha")
    private let token: String
    /// Called when a client goes away.
    var onClose: (() -> Void)?

    init(token: String) throws {
        self.token = token
        let parameters = NWParameters.tcp
        parameters.defaultProtocolStack.applicationProtocols.insert(NWProtocolWebSocket.Options(), at: 0)
        listener = try NWListener(using: parameters, on: .any)
    }

    func start() async throws -> URL {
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
                connection.start(queue: self.queue)
                self.send(#"{"type":"auth_required","ha_version":"2026.12.3"}"#, on: connection)
                self.receive(on: connection)
            }
            listener.start(queue: queue)
        }
        return URL(string: "ws://127.0.0.1:\(listener.port!.rawValue)/api/websocket")!
    }

    func stop() { listener.cancel() }

    private func send(_ text: String, on connection: NWConnection) {
        let context = NWConnection.ContentContext(identifier: "text", metadata: [NWProtocolWebSocket.Metadata(opcode: .text)])
        connection.send(content: Data(text.utf8), contentContext: context, completion: .contentProcessed { _ in })
    }

    private func receive(on connection: NWConnection) {
        connection.receiveMessage { [weak self] data, context, _, error in
            guard let self else { return }
            let isClosing = (context?.protocolMetadata(definition: NWProtocolWebSocket.definition) as? NWProtocolWebSocket.Metadata)?.opcode == .close
            if error != nil || isClosing || (data == nil && context == nil) {
                self.onClose?()
                return
            }
            if let data, let message = try? JSONDecoder().decode(JSONValue.self, from: data) {
                self.answer(message, on: connection)
            }
            self.receive(on: connection)
        }
    }

    private func answer(_ message: JSONValue, on connection: NWConnection) {
        let id = message["id"]?.intValue ?? 0
        switch message["type"]?.stringValue {
        case "auth":
            let isValid = message["access_token"]?.stringValue == token
            send(isValid ? #"{"type":"auth_ok","ha_version":"2026.12.3"}"# : #"{"type":"auth_invalid","message":"Invalid access token"}"#, on: connection)
        case "subscribe_events":
            send(#"{"id":\#(id),"type":"result","success":true,"result":null}"#, on: connection)
            send(change("todo.shopping_list", #""0""#, id), on: connection)
            send(change("switch.ac", #""on""#, id), on: connection)
        case "render_template":
            send(#"{"id":\#(id),"type":"result","success":true,"result":null}"#, on: connection)
            send(#"{"id":\#(id),"type":"event","event":{"result":[["vacuum.a","sensor.a_battery"]],"listeners":{}}}"#, on: connection)
        case "unsubscribe_events":
            send(change("sensor.a_battery", #""57""#, 1), on: connection)
            send(#"{"type":"event","event":{"event_type":"state_changed","data":{"entity_id":"switch.ac","old_state":{},"new_state":null}},"id":1}"#, on: connection)
        default:
            break
        }
    }

    private func change(_ entity: String, _ state: String, _ id: Int) -> String {
        #"{"type":"event","event":{"event_type":"state_changed","data":{"entity_id":"\#(entity)","old_state":null,"new_state":{"entity_id":"\#(entity)","state":\#(state),"attributes":{}}},"origin":"LOCAL"},"id":\#(id)}"#
    }
}

final class HomeAssistantSocketTests: XCTestCase {
    func testStreamsOnlyWatchedEntities() async throws {
        let server = try FakeHomeAssistant(token: "good")
        defer { server.stop() }
        let socket = HomeAssistantSocket(url: try await server.start(), token: "good")

        var events: [HomeAssistantSocket.Event] = []
        for try await event in socket.events(for: ["switch.ac", "vacuum.a"]) {
            events.append(event)
            if case .removed = event { break }
        }
        XCTAssertEqual(events, [
            .ready,
            .changed(HomeAssistantEntity(entityID: "switch.ac", state: "on")),
            .batterySensors(["vacuum.a": "sensor.a_battery"]),
            .changed(HomeAssistantEntity(entityID: "sensor.a_battery", state: "57")),
            .removed("switch.ac")
        ])
    }

    /// Disconnecting, or unticking a device, leaves the loop in the middle of an event.
    func testLeavingTheLoopClosesTheConnection() async throws {
        let server = try FakeHomeAssistant(token: "good")
        defer { server.stop() }
        let closed = expectation(description: "connection closed")
        closed.assertForOverFulfill = false
        server.onClose = { closed.fulfill() }
        let socket = HomeAssistantSocket(url: try await server.start(), token: "good")

        struct Failure: Error {}
        do {
            for try await _ in socket.events(for: ["switch.ac"]) { throw Failure() }
        } catch {}
        await fulfillment(of: [closed], timeout: 5)
    }

    func testRefusedTokenIsReportedAsSuch() async throws {
        let server = try FakeHomeAssistant(token: "good")
        defer { server.stop() }
        let socket = HomeAssistantSocket(url: try await server.start(), token: "stolen")
        do {
            for try await event in socket.events(for: ["switch.ac"]) { XCTFail("unexpected \(event)") }
            XCTFail("should have thrown")
        } catch {
            XCTAssertEqual(error as? HomeAssistantError, .unauthorized)
        }
    }
}
