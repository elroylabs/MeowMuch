import AppKit
import Combine
import SwiftUI

/// Owns the island panel for one screen.
///
/// The panel is always sized for the largest (expanded) island, but it's
/// click-through everywhere except the island's current shape. We decide that
/// by comparing the pointer position to `IslandViewModel.hitRect` on every mouse move:
/// - a *global* monitor sees moves while the pointer is over other apps, and
/// - the hosting view's tracking area sees moves while it's over our panel.
@MainActor
final class NotchWindowController {
    let model: IslandViewModel

    private let panel: NotchPanel
    private var monitors: [Any] = []
    private var swipeTracker = SwipeTracker()
    private var observers: Set<AnyCancellable> = []
    private var videoWatcher: FullScreenVideoWatcher?

    init(screen: NSScreen, appModel: AppModel) {
        let geometry = NotchGeometry(screen: screen)
        model = IslandViewModel(geometry: geometry, appModel: appModel)

        // Pin the panel to the top center of the screen, over the notch.
        let size = IslandMetrics.panelSize(for: geometry)
        let frame = NSRect(
            x: geometry.centerX - size.width / 2,
            y: geometry.screenTop - size.height,
            width: size.width,
            height: size.height)

        panel = NotchPanel(contentRect: frame)

        let hostingView = IslandHostingView(rootView: IslandRootView(model: model))
        // Keep SwiftUI from resizing the window to fit its content.
        hostingView.sizingOptions = []
        panel.contentView = hostingView
        panel.setFrame(frame, display: true)
        panel.orderFrontRegardless()

        hostingView.onMouseActivity = { [weak self] in self?.updateMouse() }
        installMonitors()

        // The to-do list is the only place to type.
        model.$isExpanded.combineLatest(model.$selectedTab)
            .map { isExpanded, tab in isExpanded && tab == .todos }
            .removeDuplicates()
            // Published values arrive just before they change, so wait for the change.
            .receive(on: DispatchQueue.main)
            .sink { [panel] in panel.allowsTyping = $0 }
            .store(in: &observers)
        // Clicking in another app ends typing.
        NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification, object: panel)
            .sink { [model] _ in MainActor.assumeIsolated { model.setTyping(false) } }
            .store(in: &observers)

        if let displayID = screen.displayID {
            videoWatcher = FullScreenVideoWatcher(displayID: displayID) { [weak self] in self?.setHidden($0) }
            videoWatcher?.start()
        }
    }

    /// Takes the island off the screen completely, for a full-screen video.
    func setHidden(_ isHidden: Bool) {
        if isHidden {
            model.close()
            model.setHovering(false)
            panel.ignoresMouseEvents = true
        }
        panel.isHiddenForVideo = isHidden
    }

    func close() {
        videoWatcher?.stop()
        observers.removeAll()
        monitors.forEach(NSEvent.removeMonitor)
        monitors.removeAll()
        panel.orderOut(nil)
        panel.close()
    }

    private func installMonitors() {
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged]

        // Mouse events going to other apps. Only keyboard monitoring needs
        // Accessibility permission, so this works without any prompt.
        if let global = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.updateMouse() }
        }) {
            monitors.append(global)
        }

        // Mouse events going to MeowMuch's own windows.
        if let local = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] event in
            MainActor.assumeIsolated { self?.updateMouse() }
            return event
        }) {
            monitors.append(local)
        }

        // Trackpad swipes over the island. The event is always passed on, so the lap
        // list keeps scrolling.
        if let scroll = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel, handler: { [weak self] event in
            MainActor.assumeIsolated { self?.handleScroll(event) }
            return event
        }) {
            monitors.append(scroll)
        }
    }

    private func handleScroll(_ event: NSEvent) {
        guard event.window === panel, let direction = swipeTracker.handle(event) else { return }
        // AppKit measures from the bottom left, SwiftUI from the top left.
        let point = event.locationInWindow
        let location = CGPoint(x: point.x, y: panel.frame.height - point.y)
        if model.handleSwipe(direction, at: location) {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
    }

    /// Makes the panel clickable only while the pointer is over the island, and
    /// passes hover changes on to the view model.
    private func updateMouse() {
        guard !panel.isHiddenForVideo else { return }
        // Don't collapse in the middle of a drag that started on the island, such as
        // moving the progress bar. The next move after letting go catches up.
        if !panel.ignoresMouseEvents, NSEvent.pressedMouseButtons & 1 != 0 { return }

        let inside = model.hitRect.contains(NSEvent.mouseLocation)
        if panel.ignoresMouseEvents == inside {
            panel.ignoresMouseEvents = !inside
        }
        model.setHovering(inside)
    }
}
