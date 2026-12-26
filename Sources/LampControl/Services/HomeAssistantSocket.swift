import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Home Assistant WebSocket API, used only to receive changes as they happen.
/// https://contributors.home-assistant.io/core/internals/websocket-api/
struct HomeAssistantSocket: Sendable {
    enum Event: Equatable, Sendable {
        /// Authenticated and subscribed. Refresh over REST now: nothing will be missed after it.
        case ready
        /// Battery sensor of each vacuum, keyed by vacuum entity id.
        case batterySensors([String: String])
        case changed(HomeAssistantEntity)
        case removed(String)
    }

    let url: URL
    let token: String
    var session: URLSession = HomeAssistantClient.sharedSession
    /// Silence longer than this means the connection is dead (Mac asleep, Wi-Fi change).
    var heartbeat: TimeInterval = 30

    /// Streams changes of `entityIDs` until the connection drops, then throws.
    func events(for entityIDs: Set<String>) -> AsyncThrowingStream<Event, Error> {
        AsyncThrowingStream { continuation in
            let task = session.webSocketTask(with: url)
            // Default is 1 MB, which a large attribute payload can exceed.
            task.maximumMessageSize = 16 * 1024 * 1024
            task.resume()

            let activity = Activity()
            let receiver = Task {
                do {
                    try await receive(on: task, entityIDs: entityIDs, activity: activity) { continuation.yield($0) }
                    continuation.finish()
                } catch let error as URLError {
                    continuation.finish(throwing: HomeAssistantClient.map(error))
                } catch is HomeAssistantError {
                    continuation.finish(throwing: HomeAssistantError.unauthorized)
                } catch {
                    continuation.finish(throwing: Task.isCancelled ? CancellationError() : HomeAssistantError.unreachable)
                }
                task.cancel(with: .goingAway, reason: nil)
            }
            let pinger = Task {
                while !Task.isCancelled {
                    try await Task.sleep(nanoseconds: UInt64(heartbeat * 1_000_000_000))
                    guard activity.elapsed() < heartbeat * 2 else {
                        task.cancel(with: .goingAway, reason: nil)
                        return
                    }
                    if let id = activity.nextID() {
                        try? await task.send(.string(#"{"id":\#(id),"type":"ping"}"#))
                    }
                }
            }
            continuation.onTermination = { _ in
                receiver.cancel()
                pinger.cancel()
                task.cancel(with: .goingAway, reason: nil)
            }
        }
    }

    private func receive(
        on task: URLSessionWebSocketTask,
        entityIDs: Set<String>,
        activity: Activity,
        yield: (Event) -> Void
    ) async throws {
        let decoder = JSONDecoder()
        var subscriptionID: Int?
        var batteryRequestID: Int?
        var watched = entityIDs

        while !Task.isCancelled {
            guard let data = Self.data(from: try await task.receive()) else { continue }
            activity.touch()
            guard let message = try? decoder.decode(Message.self, from: data) else { continue }

            switch message.type {
            case "auth_required":
                try await send(AuthMessage(accessToken: token), on: task)

            case "auth_invalid":
                throw HomeAssistantError.unauthorized

            case "auth_ok":
                activity.authenticated()
                let id = activity.nextID() ?? 1
                subscriptionID = id
                try await send(SubscribeMessage(id: id), on: task)

                let vacuums = entityIDs.filter { HomeAssistantEntity.domain(of: $0) == "vacuum" }.sorted()
                if !vacuums.isEmpty, let id = activity.nextID() {
                    batteryRequestID = id
                    try await send(TemplateMessage(id: id, template: Self.batteryTemplate(for: vacuums)), on: task)
                }

            case "result" where message.id == subscriptionID:
                guard message.success == true else { throw URLError(.badServerResponse) }
                yield(.ready)

            case "event" where message.id == batteryRequestID:
                guard let payload = try? decoder.decode(TemplateEvent.self, from: data) else { continue }
                let sensors = payload.batterySensors
                watched.formUnion(sensors.values)
                yield(.batterySensors(sensors))
                // One answer is enough: stop Home Assistant re-rendering it.
                if let batteryRequestID, let id = activity.nextID() {
                    try await send(UnsubscribeMessage(id: id, subscription: batteryRequestID), on: task)
                }
                batteryRequestID = nil

            case "event" where message.id == subscriptionID:
                // Every entity of the house goes through here, so check the id
                // before decoding the full state.
                guard let entityID = message.event?.data?.entityID, watched.contains(entityID) else { continue }
                if let change = try? decoder.decode(StateChangedEvent.self, from: data), let entity = change.event.data.newState {
                    yield(.changed(entity))
                } else {
                    yield(.removed(entityID))
                }

            default:
                continue
            }
        }
    }

    private func send(_ message: some Encodable, on task: URLSessionWebSocketTask) async throws {
        let data = try JSONEncoder().encode(message)
        try await task.send(.string(String(decoding: data, as: UTF8.self)))
    }

    private static func data(from message: URLSessionWebSocketTask.Message) -> Data? {
        switch message {
        case .string(let text): return Data(text.utf8)
        case .data(let data):   return data
        @unknown default:       return nil
        }
    }

    /// Since 2026.8 the battery is no longer an attribute of the vacuum but a
    /// sensor of the same device, so ask Home Assistant which one it is.
    static func batteryTemplate(for vacuums: [String]) -> String {
        let list = vacuums
            .filter { id in id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == ".") } }
            .map { "'\($0)'" }
            .joined(separator: ",")
        return """
        {% set ns = namespace(pairs=[]) %}\
        {% for vacuum in [\(list)] %}\
        {% for entity in device_entities(device_id(vacuum)) \
        if entity.startswith('sensor.') and state_attr(entity, 'device_class') == 'battery' %}\
        {% set ns.pairs = ns.pairs + [[vacuum, entity]] %}\
        {% endfor %}{% endfor %}{{ ns.pairs | to_json }}
        """
    }

    // MARK: - Messages

    private struct AuthMessage: Encodable {
        let type = "auth"
        let accessToken: String
        enum CodingKeys: String, CodingKey { case type, accessToken = "access_token" }
    }

    private struct SubscribeMessage: Encodable {
        let id: Int
        let type = "subscribe_events"
        let eventType = "state_changed"
        enum CodingKeys: String, CodingKey { case id, type, eventType = "event_type" }
    }

    private struct TemplateMessage: Encodable {
        let id: Int
        let type = "render_template"
        let template: String
    }

    private struct UnsubscribeMessage: Encodable {
        let id: Int
        let type = "unsubscribe_events"
        let subscription: Int
    }

    private struct Message: Decodable {
        struct Event: Decodable {
            struct Payload: Decodable {
                let entityID: String?
                enum CodingKeys: String, CodingKey { case entityID = "entity_id" }
            }
            let data: Payload?
        }
        let id: Int?
        let type: String
        let success: Bool?
        let event: Event?
    }

    private struct StateChangedEvent: Decodable {
        struct Event: Decodable {
            struct Payload: Decodable {
                let newState: HomeAssistantEntity?
                enum CodingKeys: String, CodingKey { case newState = "new_state" }
            }
            let data: Payload
        }
        let event: Event
    }

    private struct TemplateEvent: Decodable {
        struct Event: Decodable { let result: JSONValue }
        let event: Event

        var batterySensors: [String: String] {
            var sensors: [String: String] = [:]
            for pair in event.result.arrayValue ?? [] {
                guard let pair = pair.arrayValue, pair.count == 2,
                      let vacuum = pair[0].stringValue, let sensor = pair[1].stringValue else { continue }
                sensors[vacuum] = sensors[vacuum] ?? sensor
            }
            return sensors
        }
    }

    /// Message ids and last-seen time, shared by the receiving and pinging tasks.
    private final class Activity: @unchecked Sendable {
        private let lock = NSLock()
        private var lastMessage = Date()
        private var lastID = 0
        private var isAuthenticated = false

        func touch() { lock.withLock { lastMessage = Date() } }
        func authenticated() { lock.withLock { isAuthenticated = true } }
        func elapsed() -> TimeInterval { lock.withLock { Date().timeIntervalSince(lastMessage) } }

        /// Commands are only accepted once authenticated, with increasing ids.
        func nextID() -> Int? {
            lock.withLock {
                guard isAuthenticated else { return nil }
                lastID += 1
                return lastID
            }
        }
    }
}
