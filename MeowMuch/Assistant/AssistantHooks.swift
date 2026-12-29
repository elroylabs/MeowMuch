import Foundation

/// Connects an AI coding tool to MeowMuch by adding "hooks" to the tool's settings:
/// small commands it runs at certain moments. Ours hand the event to MeowMuch and exit.
/// If MeowMuch isn't running they do nothing.
struct AssistantHooks {
    let files: [HookFile]

    init(_ provider: AssistantProvider, home: URL = .homeDirectory) {
        files = switch provider {
        case .claude: [.claudeCode(home)]
        case .gemini: [.antigravity(home), .geminiCLI(home)]
        case .chatGPT: [.codex(home)]
        }
    }

    var isInstalled: Bool { files.allSatisfy(\.isInstalled) }

    /// All of the files or none of them.
    func install() throws {
        do {
            for file in files { try file.install() }
        } catch {
            try? uninstall()
            throw error
        }
    }

    func uninstall() throws {
        for file in files { try file.uninstall() }
    }
}

/// One settings file that holds hooks.
struct HookFile {
    struct Unreadable: LocalizedError {
        let name: String
        var errorDescription: String? { "\(name) isn't plain, valid JSON, so MeowMuch left it alone." }
    }

    enum Layout {
        /// `{"hooks": {event: [{"matcher": …, "hooks": [handler]}]}}`, shared with everyone's hooks.
        case shared
        /// `{"meowmuch": {event: …}}`: every app has its own entry.
        case named
    }

    struct Event {
        let name: String
        /// Limits the event to matching tools or notifications.
        var matcher: String?
        /// Whether handlers sit inside a matcher group.
        var isGrouped = true
        var timeout = 5
    }

    let url: URL
    let provider: AssistantProvider
    let events: [Event]
    var layout = Layout.shared
    /// What the tool wants printed. Most are happy with nothing.
    var reply: String?

    private static let entryName = "meowmuch"

    // MARK: - The tools

    static func claudeCode(_ home: URL) -> HookFile {
        HookFile(
            url: home.appending(path: ".claude/settings.json"), provider: .claude,
            events: [
                Event(name: "UserPromptSubmit"),
                Event(name: "PreToolUse", matcher: "AskUserQuestion|ExitPlanMode"),
                Event(name: "PermissionRequest"),
                Event(name: "PermissionDenied"),
                Event(name: "Notification", matcher: "elicitation_dialog|elicitation_url_dialog"),
                Event(name: "PostToolUse"),
                Event(name: "PostToolUseFailure"),
                Event(name: "TaskCreated"),
                Event(name: "TaskCompleted"),
                Event(name: "Stop"),
                Event(name: "StopFailure"),
                Event(name: "Interrupt"),
                Event(name: "SessionEnd"),
            ])
    }

    /// Codex skips new hooks until you approve them with `/hooks`.
    static func codex(_ home: URL) -> HookFile {
        HookFile(
            url: home.appending(path: ".codex/hooks.json"), provider: .chatGPT,
            events: [
                Event(name: "UserPromptSubmit"),
                Event(name: "PermissionRequest"),
                Event(name: "PostToolUse"),
                Event(name: "Stop"),
                // Codex allows these two at most 3 seconds.
                Event(name: "Interrupt", timeout: 3),
                Event(name: "SessionEnd", timeout: 3),
            ])
    }

    /// Google's current tool. It has no event for "waiting for your permission".
    static func antigravity(_ home: URL) -> HookFile {
        HookFile(
            url: home.appending(path: ".gemini/config/hooks.json"), provider: .gemini,
            events: [
                Event(name: "PreInvocation", isGrouped: false),
                Event(name: "PostToolUse", matcher: "*"),
                Event(name: "Stop", isGrouped: false),
            ],
            layout: .named,
            // Anything but "continue" lets it stop. Other events ignore this.
            reply: #"{"decision":""}"#)
    }

    /// The older tool, still used with work accounts and API keys. Its timeouts are in
    /// milliseconds.
    static func geminiCLI(_ home: URL) -> HookFile {
        HookFile(
            url: home.appending(path: ".gemini/settings.json"), provider: .gemini,
            events: [
                Event(name: "BeforeAgent", timeout: 5000),
                Event(name: "Notification", matcher: "ToolPermission", timeout: 5000),
                Event(name: "AfterTool", timeout: 5000),
                Event(name: "AfterAgent", timeout: 5000),
                Event(name: "SessionEnd", timeout: 5000),
            ])
    }

    // MARK: - Editing

    /// Identifies our entries, so we never touch anyone else's.
    private var marker: String { "MeowMuch/\(provider.socketName)" }

    private var command: String {
        let send = #"/usr/bin/nc -U -w 2 "$HOME/Library/Application Support/\#(marker)" >/dev/null 2>&1"#
        return reply.map { "\(send); echo '\($0)'" } ?? "\(send) || true"
    }

    var isInstalled: Bool {
        guard let settings = try? readSettings() else { return false }
        switch layout {
        case .named: return settings[Self.entryName] != nil
        case .shared:
            guard let hooks = settings["hooks"] as? [String: Any] else { return false }
            return hooks.values.contains { ($0 as? [Any])?.contains(where: isOurs) ?? false }
        }
    }

    func install() throws {
        try edit { hooks in
            for event in events {
                let handler: [String: Any] = ["type": "command", "command": command, "timeout": event.timeout]
                var entry = handler
                if event.isGrouped {
                    entry = ["hooks": [handler]]
                    entry["matcher"] = event.matcher
                }
                hooks[event.name] = (hooks[event.name] as? [Any] ?? []) + [entry]
            }
        }
    }

    func uninstall() throws {
        guard isInstalled else { return }
        try edit { _ in }
    }

    /// Removes our entries, applies `change`, and saves. Everything else is kept.
    private func edit(_ change: (inout [String: Any]) -> Void) throws {
        var settings = try readSettings()
        var hooks: [String: Any] = [:]
        if layout == .shared {
            guard settings["hooks"] == nil || settings["hooks"] is [String: Any] else { throw unreadable }
            hooks = settings["hooks"] as? [String: Any] ?? [:]
            for (name, value) in hooks {
                guard let groups = value as? [Any], groups.contains(where: isOurs) else { continue }
                let others = groups.filter { !isOurs($0) }
                hooks[name] = others.isEmpty ? nil : others
            }
        }
        change(&hooks)
        settings[layout == .shared ? "hooks" : Self.entryName] = hooks.isEmpty ? nil : hooks

        let data = try JSONSerialization.data(
            withJSONObject: settings, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        // Follow a symlink instead of replacing it: some people keep settings elsewhere.
        let url = url.resolvingSymlinksInPath()
        let files = FileManager.default
        try files.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if files.fileExists(atPath: url.path) {
            let backup = url.appendingPathExtension("meowmuch-backup")
            try? files.removeItem(at: backup)
            try files.copyItem(at: url, to: backup)
        }
        try data.write(to: url, options: .atomic)
    }

    private func readSettings() throws -> [String: Any] {
        guard FileManager.default.fileExists(atPath: url.path) else { return [:] }
        let data = try Data(contentsOf: url)
        if data.isEmpty { return [:] }
        guard let settings = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw unreadable
        }
        return settings
    }

    private var unreadable: Unreadable {
        Unreadable(name: "~/" + url.pathComponents.suffix(2).joined(separator: "/"))
    }

    private func isOurs(_ group: Any) -> Bool {
        let hooks = (group as? [String: Any])?["hooks"] as? [[String: Any]] ?? []
        return hooks.contains { ($0["command"] as? String)?.contains(marker) ?? false }
    }
}
