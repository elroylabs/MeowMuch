import Combine
import Foundation

/// The stopwatch itself: start, pause, reset, lap, and saving to disk.
///
/// Nothing here counts timer ticks. We remember *when* the stopwatch started and
/// subtract, so it stays exact no matter how often the UI redraws.
/// `ContinuousClock` is monotonic (unaffected by changes to the Mac's clock) and
/// keeps going while the Mac sleeps.
@MainActor
final class Stopwatch: ObservableObject {
    struct Lap: Codable, Identifiable, Equatable {
        /// 1 for the first lap, 2 for the second...
        let id: Int
        /// Duration of this lap alone.
        let time: TimeInterval
        /// Stopwatch reading when the lap was taken.
        let total: TimeInterval
    }

    /// Oldest first.
    @Published private(set) var laps: [Lap] = []
    /// When the current run began, or nil while paused.
    @Published private(set) var runningSince: ContinuousClock.Instant?
    /// Time from earlier runs, before the last pause.
    @Published private(set) var accumulated: TimeInterval = 0

    private let clock = ContinuousClock()
    private let store: UserDefaults
    private static let storageKey = "stopwatchState"

    init(store: UserDefaults = .standard) {
        self.store = store
        restore()
    }

    var isRunning: Bool { runningSince != nil }
    /// False when freshly reset.
    var hasStarted: Bool { isRunning || accumulated > 0 }

    /// The current reading in seconds. Views call this each time they redraw.
    var elapsed: TimeInterval { accumulated + currentRun }

    private var currentRun: TimeInterval {
        guard let runningSince else { return 0 }
        return (clock.now - runningSince) / .seconds(1)
    }

    // MARK: - Controls

    /// Start, pause, or resume, whichever applies.
    func toggle() {
        if isRunning {
            accumulated = elapsed
            runningSince = nil
        } else {
            runningSince = clock.now
        }
        save()
    }

    func reset() {
        runningSince = nil
        accumulated = 0
        laps = []
        save()
    }

    /// Records a lap. Ignored unless running.
    func lap() {
        guard isRunning else { return }
        let total = elapsed
        laps.append(Lap(id: laps.count + 1, time: total - (laps.last?.total ?? 0), total: total))
        save()
    }

    // MARK: - Persistence

    /// Monotonic timestamps mean nothing after a reboot, so the saved copy uses
    /// the wall-clock start time instead.
    private struct SavedState: Codable {
        var accumulated: TimeInterval
        var startedAt: Date?
        var laps: [Lap]
    }

    /// Called on every change, so the state survives even a crash or force quit.
    func save() {
        let state = SavedState(
            accumulated: accumulated,
            startedAt: isRunning ? Date(timeIntervalSinceNow: -currentRun) : nil,
            laps: laps)
        store.set(try? JSONEncoder().encode(state), forKey: Self.storageKey)
    }

    private func restore() {
        guard let data = store.data(forKey: Self.storageKey),
              let state = try? JSONDecoder().decode(SavedState.self, from: data) else { return }
        laps = state.laps
        accumulated = state.accumulated
        if let startedAt = state.startedAt {
            // Count the time that passed while the app was closed.
            let awayTime = max(0, Date().timeIntervalSince(startedAt))
            runningSince = clock.now - .seconds(awayTime)
        }
    }
}
