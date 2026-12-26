import Foundation

@MainActor
final class AutomationScheduler {
    var onFire: ((Automation) -> Void)?

    private var timer: Timer?
    private var automations: [Automation] = []
    private var lastFired: [UUID: Date] = [:]
    private let calendar = Calendar.current

    var isRunning: Bool { timer != nil }

    func start(with automations: [Automation]) {
        update(automations: automations)
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func update(automations: [Automation]) {
        self.automations = automations
        if automations.contains(where: \.isEnabled) {
            if timer == nil { scheduleNextMinute() }
        } else {
            stop()
        }
    }

    /// Runs what is due at `now`, at most once per minute and per automation.
    func fireDueAutomations(at now: Date) {
        for automation in automations where automation.shouldFire(at: now, calendar: calendar) {
            if let last = lastFired[automation.id] ?? automation.lastFiredDate,
               calendar.isDate(last, equalTo: now, toGranularity: .minute) { continue }
            lastFired[automation.id] = now
            onFire?(automation)
        }
    }

    /// Re-aimed at the next full minute each time, so it never drifts, even after sleep.
    private func scheduleNextMinute() {
        timer?.invalidate()
        let now = Date()
        let next = calendar.nextDate(after: now, matching: DateComponents(second: 0), matchingPolicy: .nextTime)
            ?? now.addingTimeInterval(60)
        let timer = Timer(fire: next, interval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.timer != nil else { return }
                self.fireDueAutomations(at: Date())
                self.scheduleNextMinute()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
}
