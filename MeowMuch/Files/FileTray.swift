import AppKit

struct TrayFile: Identifiable, Equatable {
    let id = UUID()
    var url: URL
    /// Finds the file again if it's moved or renamed.
    fileprivate(set) var bookmark: Data
    var isMissing = false
}

/// Files parked in the island. It only remembers where they are: nothing is copied,
/// and removing one from the tray never touches the file.
@MainActor
final class FileTray: ObservableObject {
    @Published private(set) var files: [TrayFile] = [] {
        didSet { defaults.set(files.map(\.bookmark), forKey: Self.key) }
    }

    private static let key = "trayFiles"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let bookmarks = defaults.array(forKey: Self.key) as? [Data] ?? []
        files = bookmarks.compactMap { bookmark in
            Self.resolve(bookmark).map { TrayFile(url: $0, bookmark: bookmark) }
        }
    }

    func add(_ urls: [URL]) {
        for url in urls where url.isFileURL {
            let url = url.standardizedFileURL
            guard !files.contains(where: { $0.url == url }),
                  let bookmark = try? url.bookmarkData() else { continue }
            files.insert(TrayFile(url: url, bookmark: bookmark), at: 0)
        }
    }

    func remove(_ file: TrayFile) { files.removeAll { $0.id == file.id } }
    func clear() { files = [] }

    /// Follows files that moved, and notices ones that are gone.
    func refresh() {
        let updated = files.map { file in
            var file = file
            if let url = Self.resolve(file.bookmark) { file.url = url }
            file.isMissing = !FileManager.default.fileExists(atPath: file.url.path)
            return file
        }
        if updated != files { files = updated }
    }

    private static func resolve(_ bookmark: Data) -> URL? {
        var isStale = false
        // Don't mount network drives just to look.
        return try? URL(
            resolvingBookmarkData: bookmark, options: [.withoutUI, .withoutMounting],
            bookmarkDataIsStale: &isStale
        ).standardizedFileURL
    }
}

enum AirDrop {
    /// Opens macOS's AirDrop window, where you pick who to send to.
    @MainActor
    static func send(_ urls: [URL]) {
        guard !urls.isEmpty, let service = NSSharingService(named: .sendViaAirDrop),
              service.canPerform(withItems: urls) else { return NSSound.beep() }
        // Otherwise the window can open behind the app you're using.
        NSApp.activate()
        service.perform(withItems: urls)
    }
}
