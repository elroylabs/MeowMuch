import Foundation

/// The few details MeowMuch needs from a hook message. Everything else in the
/// message, such as file contents and command output, is dropped straight away.
struct AssistantEvent: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        /// A turn began. The prompt is nil when the assistant started the turn itself.
        case started(prompt: String?)
        /// A tool finished, so the work is still going.
        case progressed
        /// The assistant is thinking. This is a new turn if the last one had ended.
        case modelCalled(prompt: String?)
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

extension AssistantEvent {
    /// Returns nil for anything MeowMuch doesn't use.
    init?(json data: Data) {
        guard let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
        if object["hookEventName"] is String {
            self.init(antigravity: object)
        } else {
            self.init(object)
        }
    }

    /// Claude Code, Codex and Gemini CLI send nearly the same messages.
    private init?(_ object: [String: Any]) {
        guard let sessionID = object["session_id"] as? String,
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
        case "UserPromptSubmit", "BeforeAgent":
            return .started(prompt: title(from: object["prompt"] as? String ?? ""))
        case "PreToolUse", "PermissionRequest", "Notification":
            // The hooks only ask for the PreToolUse and Notification cases that wait for you.
            return .needsInput
        case "PostToolUse", "AfterTool":
            return todoList(object) ?? .progressed
        case "PostToolUseFailure", "PermissionDenied":
            return .progressed
        case "TaskCreated":
            return (object["task_id"] as? String).map { .taskCreated(id: $0) }
        case "TaskCompleted":
            return (object["task_id"] as? String).map { .taskCompleted(id: $0) }
        case "Stop", "AfterAgent":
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

    /// Each tool has its own name for updating the to-do list.
    private static func todoList(_ object: [String: Any]) -> Kind? {
        let key: String
        switch object["tool_name"] as? String {
        case "TodoWrite", "write_todos": key = "todos"
        case "update_plan": key = "plan"
        default: return nil
        }
        guard let input = object["tool_input"] as? [String: Any],
              let items = input[key] as? [[String: Any]] else { return nil }
        let statuses = items.compactMap { $0["status"] as? String }.filter { $0 != "cancelled" }
        return .todoList(done: statuses.filter { $0 == "completed" }.count, total: statuses.count)
    }

    /// Antigravity names everything differently, and has no "turn started" event.
    private init?(antigravity object: [String: Any]) {
        guard let conversation = object["conversationId"] as? String else { return nil }
        let root = object["rootConversationId"] as? String ?? conversation
        let isSubagent = root != conversation

        switch object["hookEventName"] as? String {
        case "PreInvocation" where !isSubagent:
            kind = .modelCalled(prompt: Self.title(from: object["lastUserInput"] as? String ?? ""))
        case "Stop" where !isSubagent:
            kind = switch object["terminationReason"] as? String {
            case "ERROR": .failed
            case "USER_CANCELED": .interrupted
            default: .finished
            }
        case "PreInvocation", "PostToolUse", "Stop": kind = .progressed
        default: return nil
        }

        sessionID = root
        agentID = isSubagent ? conversation : nil
        let folders = object["workspacePaths"] as? [String] ?? []
        folder = ((folders.first ?? object["cwd"] as? String ?? "") as NSString).lastPathComponent
        sessionTitle = nil
    }

    /// The prompt's first line. Turns the assistant starts itself begin with a tag, not words.
    private static func title(from prompt: String) -> String? {
        let text = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !text.hasPrefix("<") else { return nil }
        return String(text.prefix { !$0.isNewline }.prefix(120))
    }
}
