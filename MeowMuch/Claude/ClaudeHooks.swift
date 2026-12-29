import Foundation

/// Connects Claude Code to MeowMuch by adding "hooks" to Claude Code's settings file:
/// small commands it runs at certain moments. Ours hand the event to MeowMuch and exit.
/// If MeowMuch isn't running they do nothing.
struct ClaudeHooks {
    enum HookError: LocalizedError {
        case unreadableSettings
        var errorDescription: String? {
            "Claude Code's settings file isn't valid JSON, so MeowMuch left it alone."
        }
    }

    var settingsURL = URL.homeDirectory.appending(path: ".claude/settings.json")

    /// Identifies our entries, so we never touch anyone else's.
    private static let marker = "MeowMuch/claude.sock"
    private static let command =
        #"/usr/bin/nc -U -w 2 "$HOME/Library/Application Support/MeowMuch/claude.sock" >/dev/null 2>&1 || true"#

    /// The moments to hear about. Some are limited to matching tools or notifications.
    private static let events: [(name: String, matcher: String?)] = [
        ("UserPromptSubmit", nil),
        ("PreToolUse", "AskUserQuestion|ExitPlanMode"),
        ("PermissionRequest", nil),
        ("PermissionDenied", nil),
        ("Notification", "elicitation_dialog|elicitation_url_dialog"),
        ("PostToolUse", nil),
        ("PostToolUseFailure", nil),
        ("TaskCreated", nil),
        ("TaskCompleted", nil),
        ("Stop", nil),
        ("StopFailure", nil),
        ("Interrupt", nil),
        ("SessionEnd", nil),
    ]

    var isInstalled: Bool {
        guard let hooks = (try? readSettings())?["hooks"] as? [String: Any] else { return false }
        return hooks.values.contains { ($0 as? [Any])?.contains(where: Self.isOurs) ?? false }
    }

    func install() throws {
        try edit { hooks in
            for event in Self.events {
                var group: [String: Any] = [
                    "hooks": [["type": "command", "command": Self.command, "timeout": 5] as [String: Any]]
                ]
                group["matcher"] = event.matcher
                hooks[event.name] = (hooks[event.name] as? [Any] ?? []) + [group]
            }
        }
    }

    func uninstall() throws {
        try edit { _ in }
    }

    /// Removes our entries, applies `change`, and saves. Everything else is kept.
    private func edit(_ change: (inout [String: Any]) -> Void) throws {
        var settings = try readSettings()
        guard settings["hooks"] == nil || settings["hooks"] is [String: Any] else {
            throw HookError.unreadableSettings
        }
        var hooks = settings["hooks"] as? [String: Any] ?? [:]
        for (name, value) in hooks {
            guard let groups = value as? [Any], groups.contains(where: Self.isOurs) else { continue }
            let others = groups.filter { !Self.isOurs($0) }
            hooks[name] = others.isEmpty ? nil : others
        }
        change(&hooks)
        settings["hooks"] = hooks.isEmpty ? nil : hooks

        let data = try JSONSerialization.data(
            withJSONObject: settings, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        // Follow a symlink instead of replacing it: some people keep settings elsewhere.
        let url = settingsURL.resolvingSymlinksInPath()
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
        guard FileManager.default.fileExists(atPath: settingsURL.path) else { return [:] }
        let data = try Data(contentsOf: settingsURL)
        if data.isEmpty { return [:] }
        guard let settings = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw HookError.unreadableSettings
        }
        return settings
    }

    private static func isOurs(_ group: Any) -> Bool {
        let hooks = (group as? [String: Any])?["hooks"] as? [[String: Any]] ?? []
        return hooks.contains { ($0["command"] as? String)?.contains(marker) ?? false }
    }
}
