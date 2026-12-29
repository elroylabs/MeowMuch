import Combine
import Foundation

/// Something worth showing beside the notch while the island is collapsed.
enum LiveActivity: String, CaseIterable, Identifiable {
    case stopwatch, music, claude

    /// The ones you can put first in Settings. Claude decides by urgency instead.
    static let prioritizable: [LiveActivity] = [.stopwatch, .music]

    var id: String { rawValue }

    var title: String {
        switch self {
        case .stopwatch: "Stopwatch"
        case .music: "Music"
        case .claude: "Claude"
        }
    }
}

/// App-wide state shared by every island window (one per display).
@MainActor
final class AppModel: ObservableObject {
    let stopwatch = Stopwatch()
    let nowPlaying: NowPlayingModel
    let claude = ClaudeActivityModel()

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

    private var observers: Set<AnyCancellable> = []

    init(nowPlayingProvider: NowPlayingProvider? = nil) {
        nowPlaying = NowPlayingModel(provider: nowPlayingProvider ?? MediaRemoteProvider())
        priority = UserDefaults.standard.string(forKey: SettingsKey.activityPriority)
            .flatMap(LiveActivity.init) ?? .stopwatch
        showsPet = UserDefaults.standard.object(forKey: SettingsKey.showsPet) as? Bool ?? true

        // Pass changes along, so the islands redraw and resize.
        stopwatch.objectWillChange
            .merge(with: nowPlaying.objectWillChange, claude.objectWillChange)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &observers)
    }

    /// What to show beside the notch. A paused stopwatch stays visible (dimmed) but
    /// gives way to music, so it can't hide the song you're listening to. Claude takes over
    /// when it finishes or needs you; while it works, its bar sits below the others.
    var liveActivity: LiveActivity? {
        if claude.urgent != nil { return .claude }
        return switch (stopwatch.isRunning, nowPlaying.isActive) {
        case (true, true): priority
        case (true, false): .stopwatch
        case (false, true): .music
        case (false, false):
            if claude.featured != nil { .claude } else if stopwatch.hasStarted { .stopwatch } else { nil }
        }
    }
}
