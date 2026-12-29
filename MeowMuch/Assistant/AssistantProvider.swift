import SwiftUI

/// Whose tasks to show. You pick one in Settings.
enum AssistantProvider: String, CaseIterable, Identifiable, Sendable {
    case claude, gemini, chatGPT

    var id: String { rawValue }

    var title: String {
        switch self {
        case .claude: "Claude"
        case .gemini: "Gemini"
        case .chatGPT: "ChatGPT"
        }
    }

    /// The apps that can report their progress. Ordinary chats have no way to.
    var tools: String {
        switch self {
        case .claude: "Claude Code"
        case .gemini: "Antigravity or Gemini CLI"
        case .chatGPT: "Codex"
        }
    }

    /// Bar and icon color while working.
    var color: Color {
        switch self {
        case .claude: Color(red: 0.87, green: 0.49, blue: 0.36)
        case .gemini: Color(red: 0.42, green: 0.62, blue: 1)
        case .chatGPT: Color(red: 0.80, green: 0.82, blue: 0.86)
        }
    }

    /// Each provider has its own socket, so events from the others never get in.
    var socketName: String { "\(rawValue.lowercased()).sock" }
}
