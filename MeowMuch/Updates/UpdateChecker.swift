import AppKit

/// Asks GitHub whether there's a newer MeowMuch. It never downloads or installs anything:
/// "Download" opens the release page in your browser.
@MainActor
final class UpdateChecker: ObservableObject {
    enum Status: Equatable { case idle, checking, upToDate, failed }

    static let website = URL(string: "https://github.com/Turkeytowel/MeowMuch")!
    private static let latestRelease = URL(string: "https://api.github.com/repos/Turkeytowel/MeowMuch/releases/latest")!

    @Published private(set) var status = Status.idle
    /// The newest version, if it's newer than this one.
    @Published private(set) var newVersion: String?
    /// The new version you already know about, so the gear loses its dot.
    @Published private var seenVersion: String?

    @Published var checksAutomatically: Bool {
        didSet {
            defaults.set(checksAutomatically, forKey: SettingsKey.checksForUpdates)
            if checksAutomatically { checkIfDue() }
        }
    }

    let currentVersion: String

    private let defaults: UserDefaults
    private let fetch: (URL) async throws -> Data
    private var timer: Timer?

    init(
        currentVersion: String = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0",
        defaults: UserDefaults = .standard,
        fetch: @escaping (URL) async throws -> Data = UpdateChecker.download
    ) {
        self.currentVersion = currentVersion
        self.defaults = defaults
        self.fetch = fetch
        checksAutomatically = defaults.object(forKey: SettingsKey.checksForUpdates) as? Bool ?? true
        seenVersion = defaults.string(forKey: SettingsKey.seenUpdate)
        // Found earlier, and still not installed.
        if let found = defaults.string(forKey: SettingsKey.foundUpdate), Self.isNewer(found, than: currentVersion) {
            newVersion = found
        }
    }

    var showsDot: Bool { newVersion != nil && newVersion != seenVersion }

    func start() {
        checkIfDue()
        // Hourly, because a Mac that sleeps would keep missing a daily timer.
        timer = .scheduledTimer(withTimeInterval: 3600, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkIfDue() }
        }
        timer?.tolerance = 600
    }

    func markSeen() {
        guard showsDot else { return }
        seenVersion = newVersion
        defaults.set(newVersion, forKey: SettingsKey.seenUpdate)
    }

    func openDownloadPage() {
        NSWorkspace.shared.open(Self.website.appending(path: "releases/latest"))
    }

    /// Once a day.
    private func checkIfDue() {
        let last = defaults.object(forKey: SettingsKey.lastUpdateCheck) as? Date ?? .distantPast
        // A date in the future means the clock was changed.
        guard checksAutomatically, !(0..<24 * 3600).contains(Date().timeIntervalSince(last)) else { return }
        Task { await check() }
    }

    func check() async {
        guard status != .checking else { return }
        status = .checking
        do {
            struct Release: Decodable { let tag_name: String }
            let release = try JSONDecoder().decode(Release.self, from: try await fetch(Self.latestRelease))
            let version = release.tag_name.hasPrefix("v") ? String(release.tag_name.dropFirst()) : release.tag_name
            guard Self.numbers(in: version) != nil else { throw URLError(.cannotParseResponse) }

            defaults.set(Date(), forKey: SettingsKey.lastUpdateCheck)
            defaults.set(version, forKey: SettingsKey.foundUpdate)
            newVersion = Self.isNewer(version, than: currentVersion) ? version : nil
            status = .upToDate
        } catch {
            status = .failed
        }
    }

    nonisolated static func isNewer(_ version: String, than other: String) -> Bool {
        guard var a = numbers(in: version), var b = numbers(in: other) else { return false }
        // So that 1.1 and 1.1.0 are the same.
        while a.count < b.count { a.append(0) }
        while b.count < a.count { b.append(0) }
        return b.lexicographicallyPrecedes(a)
    }

    /// "1.10" -> [1, 10], or nil if it isn't a version number.
    nonisolated private static func numbers(in version: String) -> [Int]? {
        let parts = version.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        guard parts.count <= 4, parts.allSatisfy({ $0 != nil && $0! >= 0 }) else { return nil }
        return parts.compactMap { $0 }
    }

    /// Ephemeral, so no cookies or cache are kept.
    nonisolated static func download(_ url: URL) async throws -> Data {
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }
}
