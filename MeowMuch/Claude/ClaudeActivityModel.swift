import Combine
import Foundation

/// One Claude Code session and how its current task is going.
struct ClaudeSession: Identifiable, Equatable {
    enum State { case working, needsInput, finished, failed }

    let id: String
    /// The request, or the session's title if we haven't seen one.
    var title: String
    /// The name Claude or the user gave the whole session, if any.
    var sessionTitle: String?
    var folder: String
    var state = State.working
    var startedAt = Date()
    var endedAt: Date?
    var lastEventAt = Date()

    /// From Claude's own task list. Many tasks don't have one.
    var tasksDone = 0
    var tasksTotal = 0

    /// How full the bar is, from 0 to 1. Nil means there's no way to know.
    var progress: Double? {
        if state == .finished { return 1 }
        return tasksTotal > 0 ? Double(tasksDone) / Double(tasksTotal) : nil
    }

    /// A few words for beside the notch.
    var shortName: String {
        if let sessionTitle, !sessionTitle.isEmpty { return sessionTitle }
        return Self.withoutLeadIn(title)
    }

    /// "can you please add a gear" -> "Add a gear", so the useful words fit.
    static func withoutLeadIn(_ text: String) -> String {
        let leadIns = [
            "can you", "could you", "would you", "will you", "i want you to", "i need you to",
            "i'd like you to", "help me", "please", "also", "yes", "ok", "okay", "now", "hey", "claude",
        ]
        var rest = Substring(text)
        while let leadIn = leadIns.first(where: { startsWithWords($0, in: rest) }) {
            rest = rest.dropFirst(leadIn.count).drop { !$0.isLetter && !$0.isNumber }
        }
        if rest.isEmpty { return text }
        return rest.prefix(1).uppercased() + rest.dropFirst()
    }

    /// Whole words only, so "now" doesn't match "nowhere".
    private static func startsWithWords(_ words: String, in text: Substring) -> Bool {
        guard text.lowercased().hasPrefix(words) else { return false }
        return text.dropFirst(words.count).first.map { $0 == " " || $0 == "," } ?? false
    }

    fileprivate var createdTasks: Set<String> = []
    fileprivate var completedTasks: Set<String> = []
    /// Who asked for input: a subagent's ID, or nil for the main conversation.
    fileprivate var waitingAgentID: String?
}

/// Follows Claude Code sessions using the messages its hooks send.
@MainActor
final class ClaudeActivityModel: ObservableObject {
    /// Newest first.
    @Published private(set) var sessions: [ClaudeSession] = []
    /// A session that ended moments ago, shown beside the notch for a few seconds.
    @Published private(set) var justEndedID: String?

    /// How long a result stays beside the notch.
    var resultDuration: TimeInterval = 8

    private lazy var server = ClaudeEventServer { [weak self] in self?.handle($0) }
    private var clearResultTask: Task<Void, Never>?
    private var cleanupTimer: Timer?

    func start() {
        server.start()
        cleanupTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.removeOldSessions() }
        }
    }

    func stop() {
        server.stop()
        cleanupTimer?.invalidate()
    }

    /// Something you'd want to know right now, so it goes ahead of music and the stopwatch.
    var urgent: ClaudeSession? {
        sessions.first { $0.state == .needsInput } ?? sessions.first { $0.id == justEndedID }
    }

    /// The session to show while the island is collapsed.
    var featured: ClaudeSession? {
        urgent ?? sessions.first { $0.state == .working }
    }

    func handle(_ event: ClaudeEvent) {
        switch event.kind {
        case .interrupted, .sessionEnded:
            // A session that finished and then closed still gets its moment.
            if event.kind == .sessionEnded, event.sessionID == justEndedID { return }
            sessions.removeAll { $0.id == event.sessionID }
            return
        default: break
        }

        var session = sessions.first { $0.id == event.sessionID }
            ?? ClaudeSession(id: event.sessionID, title: "", folder: event.folder)
        session.lastEventAt = Date()
        if let title = event.sessionTitle { session.sessionTitle = title }

        switch event.kind {
        case .started(let prompt):
            if session.state != .working || prompt != nil { session.startedAt = Date() }
            if let prompt { session.title = prompt }
            // A finished list belongs to the last request. Keep one that's half done.
            if session.tasksDone == session.tasksTotal {
                session.createdTasks = []
                session.completedTasks = []
                session.tasksDone = 0
                session.tasksTotal = 0
            }
            resumeWorking(&session)

        case .progressed:
            // While one agent waits for you, others may carry on.
            if session.state != .needsInput || session.waitingAgentID == event.agentID {
                // A straggling subagent shouldn't restart a finished session.
                if event.agentID == nil || session.endedAt == nil { resumeWorking(&session) }
            }

        case .needsInput:
            session.state = .needsInput
            session.waitingAgentID = event.agentID

        case .taskCreated(let id):
            session.createdTasks.insert(id)
            countTasks(&session)
        case .taskCompleted(let id):
            session.completedTasks.insert(id)
            countTasks(&session)
        case .todoList(let done, let total):
            if event.agentID == nil {
                session.tasksDone = done
                session.tasksTotal = total
            }

        case .waitingForAgents:
            resumeWorking(&session)
        case .finished:
            end(&session, as: .finished)
        case .failed:
            end(&session, as: .failed)
        case .interrupted, .sessionEnded:
            break
        }

        if session.title.isEmpty { session.title = event.sessionTitle ?? "Claude task" }

        if let index = sessions.firstIndex(where: { $0.id == session.id }) {
            sessions[index] = session
        } else {
            sessions.insert(session, at: 0)
        }
    }

    private func resumeWorking(_ session: inout ClaudeSession) {
        session.state = .working
        session.endedAt = nil
        session.waitingAgentID = nil
        if justEndedID == session.id { justEndedID = nil }
    }

    private func countTasks(_ session: inout ClaudeSession) {
        session.tasksDone = session.completedTasks.count
        session.tasksTotal = session.createdTasks.union(session.completedTasks).count
    }

    private func end(_ session: inout ClaudeSession, as state: ClaudeSession.State) {
        session.state = state
        session.endedAt = Date()
        session.waitingAgentID = nil
        justEndedID = session.id

        clearResultTask?.cancel()
        clearResultTask = Task { [weak self, resultDuration] in
            try? await Task.sleep(for: .seconds(resultDuration))
            guard !Task.isCancelled else { return }
            self?.justEndedID = nil
        }
    }

    /// Forgets old results, and sessions that went quiet without saying goodbye.
    func removeOldSessions(now: Date = Date()) {
        let remaining = sessions.filter { session in
            let limit: TimeInterval = session.state == .needsInput ? 12 * 3600 : 30 * 60
            return now.timeIntervalSince(session.lastEventAt) < limit
        }
        if remaining.count != sessions.count { sessions = remaining }
    }
}
