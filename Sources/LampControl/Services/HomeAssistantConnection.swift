import Foundation

/// Keeps one instance connected: live over WebSocket, REST polling when the
/// WebSocket is refused, retries with backoff when nothing answers.
@MainActor
final class HomeAssistantConnection {
    var onStatus: ((HomeAssistantStatus) -> Void)?
    var onSnapshot: ((HomeSnapshot) -> Void)?
    var onUpdate: ((HomeUpdate) -> Void)?

    private var task: Task<Void, Never>?

    func start(provider: HomeAssistantProvider, socket: HomeAssistantSocket) {
        stop()
        task = Task { [weak self] in
            await self?.run(provider: provider, socket: socket)
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    private func run(provider: HomeAssistantProvider, socket: HomeAssistantSocket) async {
        var failures = 0
        onStatus?(.connecting)

        while !Task.isCancelled {
            do {
                for try await event in socket.events(for: provider.entityIDs) {
                    if Task.isCancelled { return }
                    switch event {
                    case .ready:
                        try await refresh(provider)
                        failures = 0
                        onStatus?(.live)
                    case .batterySensors(let sensors):
                        await provider.setBatterySensors(sensors)
                        if !sensors.isEmpty { try await refresh(provider) }
                    case .changed(let entity):
                        if let update = await provider.apply(entity), !Task.isCancelled { onUpdate?(update) }
                    case .removed(let entityID):
                        if let update = await provider.markRemoved(entityID), !Task.isCancelled { onUpdate?(update) }
                    }
                }
            } catch {
                if Task.isCancelled { return }
                if await !recover(from: error, provider: provider) { return }
            }

            failures += 1
            try? await Task.sleep(nanoseconds: UInt64(Self.delay(afterFailures: failures) * 1_000_000_000))
        }
    }

    /// Returns false when retrying is pointless.
    private func recover(from error: Error, provider: HomeAssistantProvider) async -> Bool {
        if error as? HomeAssistantError == .unauthorized || error as? HomeAssistantError == .banned {
            // Home Assistant bans addresses that keep failing to log in.
            onStatus?(.unauthorized)
            return false
        }
        do {
            try await refresh(provider)
            onStatus?(.polling)
        } catch {
            guard !Task.isCancelled else { return false }
            if error as? HomeAssistantError == .unauthorized || error as? HomeAssistantError == .banned {
                onStatus?(.unauthorized)
                return false
            }
            onStatus?(.unreachable(error.localizedDescription))
        }
        return true
    }

    private func refresh(_ provider: HomeAssistantProvider) async throws {
        let snapshot = try await provider.syncHome()
        try Task.checkCancellation()
        onSnapshot?(snapshot)
    }

    /// 2, 4, 8… seconds, capped at one minute.
    nonisolated static func delay(afterFailures failures: Int) -> TimeInterval {
        min(60, pow(2, Double(max(1, min(failures, 6)))))
    }
}
