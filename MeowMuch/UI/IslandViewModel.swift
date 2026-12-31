import AppKit
import Combine
import SwiftUI

/// What the island is currently showing.
enum IslandPresentation: Equatable {
    /// Just the notch.
    case idle
    /// Notch plus small "wings" on each side for a live activity.
    case compact(LiveActivity)
    /// The full panel with tabs.
    case expanded
}

enum IslandTab: String, CaseIterable, Identifiable {
    case music, stopwatch, calendar, todos, assistant, files, clipboard, mirror

    /// Which side of the notch each tab's button is on.
    static let left: [IslandTab] = [.music, .stopwatch, .calendar, .todos, .assistant]
    static let right: [IslandTab] = [.files, .clipboard, .mirror]

    var id: String { rawValue }

    var title: String {
        switch self {
        case .music: "Music"
        case .stopwatch: "Stopwatch and timer"
        case .calendar: "Calendar"
        case .todos: "To-dos"
        case .assistant: "AI assistant"
        case .files: "Files and AirDrop"
        case .clipboard: "Clipboard"
        case .mirror: "Mirror"
        }
    }

    var symbol: String {
        switch self {
        case .music: "music.note"
        case .stopwatch: "stopwatch"
        case .calendar: "calendar"
        case .todos: "checklist"
        case .assistant: "sparkles"
        case .files: "tray.full.fill"
        case .clipboard: "doc.on.clipboard"
        case .mirror: "web.camera"
        }
    }

    /// Nil if the activity has no tab of its own.
    init?(_ activity: LiveActivity) {
        switch activity {
        case .music: self = .music
        case .stopwatch, .timer, .clockAndMusic: self = .stopwatch
        case .assistant: self = .assistant
        case .calendar: self = .calendar
        case .charger: return nil
        }
    }
}

/// Per-screen state for one island: whether it's expanded, its size and
/// shape, and the hover/click logic.
@MainActor
final class IslandViewModel: ObservableObject {
    let geometry: NotchGeometry
    let appModel: AppModel

    @Published private(set) var isExpanded = false
    @Published private(set) var selectedTab: IslandTab = .stopwatch
    /// Whether the last tab change went to the right, so tabs slide the matching way.
    private(set) var movedForward = true
    /// Whether the stopwatch tab shows the timer instead.
    @Published var showsTimer = false
    /// Where the album art is in the panel, measured from the top left.
    var artworkFrame = CGRect.zero

    /// While you type, the island stays open even if the pointer wanders off.
    private(set) var isTyping = false

    private var isHovering = false
    private var hoverTask: Task<Void, Never>?
    private var appModelObserver: AnyCancellable?

    init(geometry: NotchGeometry, appModel: AppModel) {
        self.geometry = geometry
        self.appModel = appModel
        // Redraw whenever shared app state (activities) changes.
        appModelObserver = appModel.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }
    }

    // MARK: - Derived layout

    var presentation: IslandPresentation {
        if isExpanded { return .expanded }
        return appModel.liveActivity.map { .compact($0) } ?? .idle
    }

    /// The island's size, including the small flared "ears" at the top corners.
    var islandSize: CGSize {
        let notch = geometry.notchSize
        switch presentation {
        case .idle:
            // Room for the napping cat.
            let wings = appModel.showsPet ? 2 * IslandMetrics.petWingWidth : 0
            return CGSize(width: notch.width + wings, height: notch.height)
        case .compact(let activity):
            let bar = appModel.assistant.featured == nil ? 0 : IslandMetrics.assistantBarHeight
            return CGSize(
                width: notch.width + 2 * IslandMetrics.wingWidth(for: activity),
                height: notch.height + bar)
        case .expanded:
            return IslandMetrics.expandedSize(for: geometry)
        }
    }

    /// Radius of the concave flares where the island meets the top of the screen.
    var topRadius: CGFloat {
        switch presentation {
        case .idle: geometry.hasPhysicalNotch ? 4 : 0
        case .compact: IslandMetrics.compactTopRadius
        case .expanded: 12
        }
    }

    var bottomRadius: CGFloat {
        switch presentation {
        // The fake notch is a pill: fully rounded bottom.
        case .idle: geometry.hasPhysicalNotch ? 8 : geometry.notchSize.height / 2
        case .compact: 12
        case .expanded: 30
        }
    }

    /// The island's current area in screen coordinates, used for hover and click-through.
    var hitRect: CGRect {
        let size = islandSize
        return CGRect(
            x: geometry.centerX - size.width / 2,
            y: geometry.screenTop - size.height,
            width: size.width,
            height: size.height
        ).insetBy(dx: -IslandMetrics.hitMargin, dy: -IslandMetrics.hitMargin)
    }

    // MARK: - Interaction

    /// Expands after the hover delay; collapses as soon as the pointer leaves.
    func setHovering(_ hovering: Bool) {
        guard hovering != isHovering else { return }
        isHovering = hovering
        hoverTask?.cancel()

        if hovering {
            let delay = UserDefaults.standard.double(forKey: SettingsKey.hoverDelay)
            hoverTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled else { return }
                self?.setExpanded(true)
            }
        } else if !isTyping {
            setExpanded(false)
        }
    }

    func setTyping(_ typing: Bool) {
        guard typing != isTyping else { return }
        isTyping = typing
        if !typing, !isHovering { setExpanded(false) }
    }

    /// Closes the island even if the pointer is still over it.
    func close() {
        hoverTask?.cancel()
        isTyping = false
        setExpanded(false)
    }

    /// Something is being dragged over the island, so offer the tray and AirDrop.
    func fileDragEntered() {
        hoverTask?.cancel()
        isHovering = true
        setExpanded(true)
        if selectedTab != .files { select(.files) }
    }

    /// The mouse doesn't report normal moves during a drag, so check where it went.
    /// Waits a moment: moving between two drop areas counts as leaving one.
    func fileDragExited() {
        hoverTask?.cancel()
        hoverTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(0.3))
            guard let self, !Task.isCancelled else { return }
            setHovering(hitRect.contains(NSEvent.mouseLocation))
        }
    }

    /// Clicking the island expands it right away, skipping the hover delay.
    func handleClick() {
        hoverTask?.cancel()
        setExpanded(true)
    }

    func select(_ tab: IslandTab) {
        let tabs = IslandTab.allCases
        movedForward = tabs.firstIndex(of: tab)! > tabs.firstIndex(of: selectedTab)!
        withAnimation(IslandMetrics.spring) { selectedTab = tab }
    }

    /// A sideways swipe on the open island. On the album art it skips songs; anywhere
    /// else it switches tabs. Content follows the fingers, so left means "next".
    /// `location` is in the panel, measured from the top left.
    /// Returns whether the swipe did anything.
    func handleSwipe(_ direction: SwipeTracker.Direction, at location: CGPoint) -> Bool {
        guard isExpanded else { return false }

        let nowPlaying = appModel.nowPlaying
        if selectedTab == .music, let info = nowPlaying.info, artworkFrame.contains(location) {
            switch direction {
            case .left:
                nowPlaying.nextTrack()
                return info.canSkipNext
            case .right:
                nowPlaying.previousTrack()
                return info.canSkipPrevious
            }
        }

        let tabs = IslandTab.allCases
        guard let index = tabs.firstIndex(of: selectedTab) else { return false }
        let target = direction == .left ? index + 1 : index - 1
        guard tabs.indices.contains(target) else { return false }
        select(tabs[target])
        return true
    }

    /// The gear button. Closes the island so it isn't in the way.
    func openSettings() {
        close()
        appModel.openSettings()
    }

    private func setExpanded(_ expanded: Bool) {
        guard expanded != isExpanded else { return }
        // Open on the tab for whatever is going on.
        if expanded, var activity = appModel.ongoingActivity {
            if activity == .clockAndMusic {
                activity = appModel.latestStarted == .music ? .music : appModel.runningClock
            }
            if let tab = IslandTab(activity) { selectedTab = tab }
            if activity == .timer { showsTimer = true }
            if activity == .stopwatch { showsTimer = false }
        }
        // You've noticed, so it can stop ringing.
        if expanded { appModel.countdown.silence() }
        withAnimation(IslandMetrics.spring) {
            isExpanded = expanded
        }
    }
}
