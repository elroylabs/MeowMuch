import AppKit

/// Creates one island window per target display and rebuilds them when
/// displays are connected, disconnected, or rearranged.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let appModel = AppModel()
    let hotkeys = HotkeyCenter()
    private(set) lazy var settingsWindow = SettingsWindow(appModel: appModel, hotkeys: hotkeys)

    private var controllers: [NotchWindowController] = []
    private var lastShowOnAllDisplays = false

    func applicationWillFinishLaunching(_ notification: Notification) {
        UserDefaults.standard.register(defaults: SettingsKey.defaults)
        quitOtherCopies()
    }

    /// Two copies would draw two islands on top of each other, for example the installed
    /// one and one started from Xcode. The newest takes over.
    private func quitOtherCopies() {
        guard let bundleID = Bundle.main.bundleIdentifier else { return }
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            .filter { $0 != .current }
            .forEach { $0.terminate() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        lastShowOnAllDisplays = UserDefaults.standard.bool(forKey: SettingsKey.showOnAllDisplays)
        rebuildWindows()
        appModel.nowPlaying.start()
        appModel.assistant.start()
        appModel.calendar.start()
        appModel.clipboard.start()
        appModel.updates.start()
        appModel.battery.start()

        appModel.openSettings = { [weak self] in self?.settingsWindow.show() }
        hotkeys.onTrigger = { [appModel] action in
            switch action {
            case .startPause: appModel.stopwatch.toggle()
            case .lap: appModel.stopwatch.lap()
            case .playPause: appModel.nowPlaying.togglePlayPause()
            case .nextTrack: appModel.nowPlaying.nextTrack()
            case .previousTrack: appModel.nowPlaying.previousTrack()
            }
        }

        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(defaultsChanged),
            name: UserDefaults.didChangeNotification, object: nil)
        // The saved start time is a wall-clock time, so refresh it if the clock changes.
        NotificationCenter.default.addObserver(
            self, selector: #selector(systemClockChanged),
            name: .NSSystemClockDidChange, object: nil)
    }

    func applicationWillTerminate(_ notification: Notification) {
        appModel.stopwatch.save()
        appModel.countdown.save()
        appModel.nowPlaying.stop()
        appModel.assistant.stop()
        appModel.battery.stop()
    }

    @objc nonisolated private func systemClockChanged() {
        // This notification can arrive on a background thread.
        Task { @MainActor in
            self.appModel.stopwatch.save()
            self.appModel.countdown.save()
        }
    }

    @objc private func screensChanged() {
        rebuildWindows()
    }

    @objc private func defaultsChanged() {
        let value = UserDefaults.standard.bool(forKey: SettingsKey.showOnAllDisplays)
        guard value != lastShowOnAllDisplays else { return }
        lastShowOnAllDisplays = value
        rebuildWindows()
    }

    private func rebuildWindows() {
        controllers.forEach { $0.close() }
        controllers = targetScreens().map { NotchWindowController(screen: $0, appModel: appModel) }
    }

    /// The built-in display by default (falling back to the main display when the
    /// lid is closed), or every display when that setting is on.
    private func targetScreens() -> [NSScreen] {
        if lastShowOnAllDisplays { return NSScreen.screens }
        if let builtIn = NSScreen.screens.first(where: \.isBuiltIn) { return [builtIn] }
        return NSScreen.main.map { [$0] } ?? []
    }
}
