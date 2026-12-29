import AppKit
import IOKit.pwr_mgt

/// Notices when a video fills one display, so the island can get out of the way.
///
/// macOS has no "a video is full screen" notification, so this combines three facts,
/// none of which needs a permission:
/// - the display is showing a full-screen Space (not just a large window),
/// - a single window fills it (a browser's toolbar is a window of its own, so ordinary
///   full-screen browsing doesn't count), and
/// - the app that owns the window is keeping the display awake, as players do.
@MainActor
final class FullScreenVideoWatcher {
    private(set) var isPlaying = false

    private let displayID: CGDirectDisplayID
    private let onChange: (Bool) -> Void
    private var filter = FullScreenVideoFilter()
    /// Whether the last check found a video.
    private var wasFound = false
    private var spaceObserver: NSObjectProtocol?
    private var timer: Timer?
    /// Keep checking until then, because Spaces take a moment to finish switching.
    private var settlesAt = Date.distantPast

    init(displayID: CGDirectDisplayID, onChange: @escaping (Bool) -> Void) {
        self.displayID = displayID
        self.onChange = onChange
    }

    func start() {
        spaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.spaceChanged() }
        }
        spaceChanged()
    }

    func stop() {
        spaceObserver.map(NSWorkspace.shared.notificationCenter.removeObserver)
        spaceObserver = nil
        timer?.invalidate()
        timer = nil
    }

    private func spaceChanged() {
        settlesAt = Date() + 3
        check()
    }

    private func check() {
        let isFullScreen = DisplaySpaces.isFullScreen(displayID)
        let isFound = isFullScreen && filter.findsVideo(
            in: ScreenWindow.onScreen(), display: CGDisplayBounds(displayID), players: Self.appsKeepingDisplayAwake())

        // A video can start without the Space changing, so keep looking, but only
        // while something is full screen.
        if isFullScreen || Date() < settlesAt {
            if timer == nil {
                timer = .scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated { self?.check() }
                }
                timer?.tolerance = 0.1
            }
        } else {
            timer?.invalidate()
            timer = nil
        }

        // While a window animates in or out of full screen it can look like a video for a
        // moment, so hide only when two checks in a row agree. Come back right away.
        let isPlayingNow = isFound && wasFound
        wasFound = isFound
        guard isPlayingNow != isPlaying else { return }
        isPlaying = isPlayingNow
        onChange(isPlayingNow)
    }

    private static func appsKeepingDisplayAwake() -> Set<pid_t> {
        var result: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&result) == kIOReturnSuccess,
              let byProcess = result?.takeRetainedValue() as? [NSNumber: [[String: Any]]] else { return [] }
        // The second is the older name, which Chrome still uses.
        let types = ["PreventUserIdleDisplaySleep", "NoDisplaySleepAssertion"]
        let awake = byProcess.filter { _, assertions in
            assertions.contains { types.contains($0["AssertType"] as? String ?? "") && $0["AssertLevel"] as? Int != 0 }
        }
        return Set(awake.keys.map(\.int32Value))
    }
}

/// A window as the window server describes it, measured from the top left.
struct ScreenWindow {
    let id: CGWindowID
    let owner: pid_t
    let frame: CGRect

    static func onScreen() -> [ScreenWindow] {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
        return (list as? [[String: Any]] ?? []).compactMap { info in
            guard let id = info[kCGWindowNumber as String] as? CGWindowID,
                  let owner = info[kCGWindowOwnerPID as String] as? pid_t,
                  let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds) else { return nil }
            return ScreenWindow(id: id, owner: owner, frame: frame)
        }
    }
}

/// Picks out full-screen videos from a list of windows.
struct FullScreenVideoFilter {
    /// Windows that have played a video while filling the display. A paused player lets
    /// the display sleep again, and the island shouldn't pop up on every pause.
    private var known: Set<CGWindowID> = []

    mutating func findsVideo(in windows: [ScreenWindow], display: CGRect, players: Set<pid_t>) -> Bool {
        var found = false
        for window in windows where window.frame.intersects(display) {
            if !Self.fills(display, window.frame) {
                known.remove(window.id)
            } else if known.contains(window.id) || players.contains(window.owner) {
                known.insert(window.id)
                found = true
            }
        }
        return found
    }

    /// Full-screen windows usually stop just below the notch, so allow a gap at the top
    /// that's too small for a toolbar.
    private static func fills(_ display: CGRect, _ frame: CGRect) -> Bool {
        abs(frame.minX - display.minX) < 2 && abs(frame.maxX - display.maxX) < 2
            && frame.maxY > display.maxY - 2 && frame.minY < display.minY + 45
    }
}

/// Asks the window server which kind of Space a display is showing. There's no public way
/// to do this. If a macOS update removes it, the island simply stays visible.
private enum DisplaySpaces {
    private typealias MainConnection = @convention(c) () -> Int32
    private typealias CopySpaces = @convention(c) (Int32) -> Unmanaged<CFArray>?

    private static let functions: (MainConnection, CopySpaces)? = {
        guard let library = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY),
              let connection = dlsym(library, "SLSMainConnectionID"),
              let copySpaces = dlsym(library, "SLSCopyManagedDisplaySpaces") else { return nil }
        return (unsafeBitCast(connection, to: MainConnection.self), unsafeBitCast(copySpaces, to: CopySpaces.self))
    }()

    static func isFullScreen(_ displayID: CGDirectDisplayID) -> Bool {
        guard let (connection, copySpaces) = functions,
              let displays = copySpaces(connection())?.takeRetainedValue() as? [[String: Any]],
              let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue() else { return false }
        let name = CFUUIDCreateString(nil, uuid) as String
        // There's a single entry, "Main", when displays don't have separate Spaces.
        let display = displays.first { $0["Display Identifier"] as? String == name }
            ?? displays.first { $0["Display Identifier"] as? String == "Main" }
        let fullScreenType = 4
        return (display?["Current Space"] as? [String: Any])?["type"] as? Int == fullScreenType
    }
}
