import Foundation

/// The few details MeowMuch needs from a Claude Code hook message. Everything else in the
/// message, such as file contents and command output, is dropped straight away.
struct ClaudeEvent: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        /// A turn began. The prompt is nil when Claude started the turn itself.
        case started(prompt: String?)
        /// A tool finished, so Claude is still going.
        case progressed
        case needsInput
        case taskCreated(id: String)
        case taskCompleted(id: String)
        /// The whole to-do list at once, as older versions report it.
        case todoList(done: Int, total: Int)
        case finished
        /// The main turn ended, but subagents are still working.
        case waitingForAgents
        case failed
        case interrupted
        case sessionEnded
    }

    let sessionID: String
    /// Set when the event comes from a subagent instead of the main conversation.
    let agentID: String?
    /// The project folder's name.
    let folder: String
    let sessionTitle: String?
    let kind: Kind
}

extension ClaudeEvent {
    /// Returns nil for anything MeowMuch doesn't use.
    init?(json data: Data) {
        guard let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let sessionID = object["session_id"] as? String,
              let name = object["hook_event_name"] as? String,
              let kind = Self.kind(name, object)
        else { return nil }

        self.sessionID = sessionID
        self.kind = kind
        agentID = object["agent_id"] as? String
        folder = ((object["cwd"] as? String ?? "") as NSString).lastPathComponent
        sessionTitle = object["session_title"] as? String
    }

    private static func kind(_ name: String, _ object: [String: Any]) -> Kind? {
        switch name {
        case "UserPromptSubmit":
            return .started(prompt: title(from: object["prompt"] as? String ?? ""))
        case "PreToolUse", "PermissionRequest", "Notification":
            // The hooks only ask for the PreToolUse and Notification cases that wait for you.
            return .needsInput
        case "PostToolUse":
            if object["tool_name"] as? String == "TodoWrite",
               let input = object["tool_input"] as? [String: Any],
               let todos = input["todos"] as? [[String: Any]] {
                let done = todos.filter { $0["status"] as? String == "completed" }.count
                return .todoList(done: done, total: todos.count)
            }
            return .progressed
        case "PostToolUseFailure", "PermissionDenied":
            return .progressed
        case "TaskCreated":
            return (object["task_id"] as? String).map { .taskCreated(id: $0) }
        case "TaskCompleted":
            return (object["task_id"] as? String).map { .taskCompleted(id: $0) }
        case "Stop":
            // Only wait for subagents: a background command may be a server that never ends.
            let background = object["background_tasks"] as? [[String: Any]] ?? []
            let agentsRunning = background.contains {
                $0["agent_type"] is String && $0["status"] as? String == "running"
            }
            return agentsRunning ? .waitingForAgents : .finished
        case "StopFailure": return .failed
        case "Interrupt": return .interrupted
        case "SessionEnd": return .sessionEnded
        default: return nil
        }
    }

    /// The prompt's first line. Turns Claude starts itself begin with a tag, not words.
    private static func title(from prompt: String) -> String? {
        let text = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !text.hasPrefix("<") else { return nil }
        return String(text.prefix { !$0.isNewline }.prefix(120))
    }
}
