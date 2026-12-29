import AppKit

/// A countdown timer. Like the stopwatch, it remembers *when* it ends instead of
/// counting ticks, so it's right even after the Mac sleeps or MeowMuch restarts.
@MainActor
final class Countdown: ObservableObject {
    enum State: Equatable {
        case ready
        case running(until: ContinuousClock.Instant)
        case paused(remaining: TimeInterval)
        /// Time's up, and you haven't dismissed it yet.
        case finished
    }

    @Published private(set) var state = State.ready
    /// What it counts down from.
    @Published private(set) var length: TimeInterval

    static let presets: [Int] = [1, 3, 5, 10, 15, 25, 45, 60]
    private static let shortest: TimeInterval = 60
    private static let longest: TimeInterval = 24 * 3600
    private static let storageKey = "countdownState"
    /// If it ran out longer ago than this while MeowMuch was closed, it's old news.
    private static let staleAfter: TimeInterval = 10 * 60

    private let clock = ContinuousClock()
    private let store: UserDefaults
    private let playSound: () -> Void
    private var endTask: Task<Void, Never>?
    private var soundTask: Task<Void, Never>?

    init(store: UserDefaults = .standard, playSound: @escaping () -> Void = { NSSound(named: "Glass")?.play() }) {
        self.store = store
        self.playSound = playSound
        length = 5 * 60
        restore()
    }

    var isRunning: Bool { if case .running = state { true } else { false } }
    /// True while running or paused.
    var isActive: Bool { state != .ready && state != .finished }

    /// Seconds left. Views call this each time they redraw.
    var remaining: TimeInterval {
        switch state {
        case .ready: length
        case .running(let end): max(0, (end - clock.now) / .seconds(1))
        case .paused(let remaining): remaining
        case .finished: 0
        }
    }

    // MARK: - Controls

    /// Start, pause, or resume. After it finishes, this starts it again.
    func toggle() {
        switch state {
        case .running: change(to: .paused(remaining: remaining))
        case .ready, .finished: run(for: length)
        case .paused(let remaining): run(for: remaining)
        }
    }

    /// Back to the full length. Also dismisses "Time's up".
    func reset() { change(to: .ready) }

    /// Picks a preset and starts right away.
    func start(minutes: Int) {
        length = TimeInterval(minutes * 60)
        run(for: length)
    }

    /// Adds or takes off minutes, whether or not it's going.
    func adjust(minutes: Int) {
        let change = TimeInterval(minutes * 60)
        switch state {
        case .ready, .finished:
            length = min(max(length + change, Self.shortest), Self.longest)
            self.change(to: .ready)
        case .running, .paused:
            // Taking off more than is left would end it by surprise.
            let new = remaining + change
            guard new > 0, new <= Self.longest else { return }
            if isRunning { run(for: new) } else { self.change(to: .paused(remaining: new)) }
        }
    }

    /// Stops the sound but keeps "Time's up" on screen.
    func silence() { soundTask?.cancel() }

    private func run(for time: TimeInterval) {
        change(to: .running(until: clock.now + .seconds(time)))
    }

    private func change(to new: State) {
        endTask?.cancel()
        soundTask?.cancel()
        state = new
        save()

        switch new {
        case .running(let end):
            // This clock keeps going while the Mac sleeps, so waking up late still ends it.
            endTask = Task { [weak self, clock] in
                try? await clock.sleep(until: end)
                guard !Task.isCancelled else { return }
                self?.change(to: .finished)
            }
        case .finished:
            soundTask = Task { [playSound] in
                for _ in 0..<5 {
                    guard !Task.isCancelled else { return }
                    playSound()
                    try? await Task.sleep(for: .seconds(1.5))
                }
            }
        case .ready, .paused: break
        }
    }

    // MARK: - Persistence

    /// The saved copy uses the wall clock, because the other one restarts with the Mac.
    private struct SavedState: Codable {
        var length: TimeInterval
        var endsAt: Date?
        var pausedWith: TimeInterval?
    }

    func save() {
        var saved = SavedState(length: length)
        switch state {
        case .running: saved.endsAt = Date(timeIntervalSinceNow: remaining)
        case .paused(let remaining): saved.pausedWith = remaining
        case .ready, .finished: break
        }
        store.set(try? JSONEncoder().encode(saved), forKey: Self.storageKey)
    }

    private func restore() {
        guard let data = store.data(forKey: Self.storageKey),
              let saved = try? JSONDecoder().decode(SavedState.self, from: data) else { return }
        length = saved.length
        if let remaining = saved.pausedWith {
            state = .paused(remaining: remaining)
        } else if let endsAt = saved.endsAt {
            let left = endsAt.timeIntervalSinceNow
            if left > -Self.staleAfter { run(for: max(0, left)) } else { save() }
        }
    }

    /// "4:59", or "1:04:59" from an hour up. Rounds up, so it reaches 0:00 exactly at the end.
    static func format(_ time: TimeInterval) -> String {
        let seconds = Int(max(0, time - 0.001).rounded(.up))
        if seconds >= 3600 {
            return String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
        }
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}
