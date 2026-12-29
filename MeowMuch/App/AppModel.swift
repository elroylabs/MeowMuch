import Combine
import Foundation

/// Something worth showing beside the notch while the island is collapsed.
enum LiveActivity: String, CaseIterable, Identifiable {
    case stopwatch, timer, music, assistant, calendar

    /// The ones you can put first in Settings. The assistant and Calendar decide by urgency instead.
    static let prioritizable: [LiveActivity] = [.stopwatch, .music]

    var id: String { rawValue }

    var title: String {
        switch self {
        case .stopwatch: "Stopwatch or timer"
        case .timer: "Timer"
        case .music: "Music"
        case .assistant: "AI assistant"
        case .calendar: "Calendar"
        }
    }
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

    /// Opens the Settings window. Set by AppDelegate.
    var openSettings: () -> Void = {}

    /// Which activity wins when both are going.
    @Published var priority: LiveActivity {
        didSet { UserDefaults.standard.set(priority.rawValue, forKey: SettingsKey.activityPriority) }
    }

    /// Whether the cat lives in the island.
    @Published var showsPet: Bool {
        didSet { UserDefaults.standard.set(showsPet, forKey: SettingsKey.showsPet) }
    }

    /// The color of the open island's icons.
    @Published var iconColor: IconColor {
        didSet { UserDefaults.standard.set(iconColor.hex, forKey: SettingsKey.iconColor) }
    }

    private var observers: Set<AnyCancellable> = []

    init(nowPlayingProvider: NowPlayingProvider? = nil) {
        nowPlaying = NowPlayingModel(provider: nowPlayingProvider ?? MediaRemoteProvider())
        priority = UserDefaults.standard.string(forKey: SettingsKey.activityPriority)
            .flatMap(LiveActivity.init) ?? .stopwatch
        showsPet = UserDefaults.standard.object(forKey: SettingsKey.showsPet) as? Bool ?? true
        iconColor = UserDefaults.standard.string(forKey: SettingsKey.iconColor)
            .flatMap(IconColor.init(hex:)) ?? .white

        // Pass changes along, so the islands redraw and resize.
        stopwatch.objectWillChange
            .merge(with: countdown.objectWillChange, nowPlaying.objectWillChange, assistant.objectWillChange, calendar.objectWillChange)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &observers)
    }

    /// What to show beside the notch. A paused stopwatch stays visible (dimmed) but
    /// gives way to music, so it can't hide the song you're listening to. The assistant takes over
    /// when it finishes or needs you; while it works, its bar sits below the others.
    /// An event about to start comes next.
    /// A timer that has run out beats everything, and a running one beats the stopwatch.
    var liveActivity: LiveActivity? {
        if countdown.state == .finished { return .timer }
        if assistant.urgent != nil { return .assistant }
        if calendar.startingSoon != nil { return .calendar }
        let clock: LiveActivity = countdown.isRunning ? .timer : .stopwatch
        return switch (stopwatch.isRunning || countdown.isRunning, nowPlaying.isActive) {
        case (true, true): priority == .stopwatch ? clock : .music
        case (true, false): clock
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
