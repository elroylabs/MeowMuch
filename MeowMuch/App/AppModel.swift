import Combine
import Foundation

/// Something worth showing beside the notch while the island is collapsed.
enum LiveActivity: Hashable {
    case stopwatch, timer, music, assistant, calendar
    /// The charger was just plugged in or out.
    case charger
    /// The stopwatch or timer on one side of the notch, and music on the other.
    case clockAndMusic
}

/// App-wide state shared by every island window (one per display).
@MainActor
final class AppModel: ObservableObject {
    let stopwatch = Stopwatch()
    let countdown = Countdown()
    let nowPlaying: NowPlayingModel
    let assistant = AssistantActivityModel()
    let calendar = CalendarModel()
    let todos = TodoList()
    let tray = FileTray()
    let clipboard = ClipboardHistory()
    let mirror = MirrorCamera()
    let updates = UpdateChecker()
    let battery: BatteryMonitor

    /// Opens the Settings window. Set by AppDelegate.
    var openSettings: () -> Void = {}

    /// Whether the cat lives in the island.
    @Published var showsPet: Bool {
        didSet { UserDefaults.standard.set(showsPet, forKey: SettingsKey.showsPet) }
    }

    /// Which cat it is.
    @Published var catBreed: CatBreed {
        didSet { UserDefaults.standard.set(catBreed.rawValue, forKey: SettingsKey.catBreed) }
    }

    /// The color of the open island's icons.
    @Published var iconColor: IconColor {
        didSet { UserDefaults.standard.set(iconColor.hex, forKey: SettingsKey.iconColor) }
    }

    /// Which of the clock (stopwatch or timer) and music started last. When both are
    /// going, the cat follows this one.
    private(set) var latestStarted = LiveActivity.stopwatch

    private var observers: Set<AnyCancellable> = []

    init(nowPlayingProvider: NowPlayingProvider? = nil, battery: BatteryMonitor? = nil) {
        let battery = battery ?? BatteryMonitor()
        self.battery = battery
        nowPlaying = NowPlayingModel(provider: nowPlayingProvider ?? MediaRemoteProvider())
        showsPet = UserDefaults.standard.object(forKey: SettingsKey.showsPet) as? Bool ?? true
        catBreed = UserDefaults.standard.string(forKey: SettingsKey.catBreed)
            .flatMap(CatBreed.init) ?? .orangeTabby
        iconColor = UserDefaults.standard.string(forKey: SettingsKey.iconColor)
            .flatMap(IconColor.init(hex:)) ?? .white

        // Pass changes along, so the islands redraw and resize.
        stopwatch.objectWillChange
            .merge(with: countdown.objectWillChange, nowPlaying.objectWillChange, assistant.objectWillChange, calendar.objectWillChange)
            .merge(with: updates.objectWillChange)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &observers)

        battery.$showsChargerNotice.removeDuplicates().dropFirst()
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &observers)

        follow(stopwatch.$runningSince.map { $0 != nil }, as: .stopwatch)
        follow(countdown.$state.map { if case .running = $0 { true } else { false } }, as: .timer)
        follow(nowPlaying.$isActive, as: .music)
    }

    /// Remembers when something goes from stopped to running.
    private func follow(_ isRunning: some Publisher<Bool, Never>, as activity: LiveActivity) {
        isRunning.removeDuplicates().filter { $0 }
            .sink { [weak self] _ in self?.latestStarted = activity }
            .store(in: &observers)
    }

    /// The clock to show. A running timer beats the stopwatch.
    var runningClock: LiveActivity { countdown.isRunning ? .timer : .stopwatch }

    /// What to show beside the notch. The charger interrupts for a few seconds, except when
    /// a timer has run out.
    var liveActivity: LiveActivity? {
        battery.showsChargerNotice && countdown.state != .finished ? .charger : ongoingActivity
    }

    /// What's going on, leaving out the charger. A running clock and music share it. A paused stopwatch stays visible (dimmed) but
    /// gives way to music, so it can't hide the song you're listening to. The assistant takes over
    /// when it finishes or needs you; while it works, its bar sits below the others.
    /// An event about to start comes next.
    /// A timer that has run out beats everything.
    var ongoingActivity: LiveActivity? {
        if countdown.state == .finished { return .timer }
        if assistant.urgent != nil { return .assistant }
        if calendar.startingSoon != nil { return .calendar }
        return switch (stopwatch.isRunning || countdown.isRunning, nowPlaying.isActive) {
        case (true, true): .clockAndMusic
        case (true, false): runningClock
        case (false, true): .music
        case (false, false):
            if assistant.featured != nil {
                .assistant
            } else if countdown.isActive {
                .timer
            } else if stopwatch.hasStarted {
                .stopwatch
            } else {
                nil
            }
        }
    }
}
