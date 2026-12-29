import SwiftUI

extension AssistantSession {
    var color: Color {
        switch state {
        case .working: provider.color
        case .needsInput: .yellow
        case .finished: .green
        case .failed: .red
        }
    }

    var symbol: String {
        switch state {
        case .working: "sparkles"
        case .needsInput: "hand.raised.fill"
        case .finished: "checkmark.circle.fill"
        case .failed: "exclamationmark.triangle.fill"
        }
    }

    /// A word or two for beside the notch.
    var shortStatus: String {
        switch state {
        case .working: tasksTotal > 0 ? "\(tasksDone)/\(tasksTotal)" : elapsed
        case .needsInput: "Needs you"
        case .finished: "Done"
        case .failed: "Failed"
        }
    }

    var longStatus: String {
        let tasks = tasksTotal > 0 ? "\(tasksDone) of \(tasksTotal) tasks · " : ""
        return switch state {
        case .working: tasks + elapsed
        case .needsInput: "Waiting for your answer"
        case .finished: "Done in \(elapsed)"
        case .failed: "Stopped by an error"
        }
    }

    private var elapsed: String {
        let seconds = Int(max(0, (endedAt ?? Date()).timeIntervalSince(startedAt)))
        if seconds < 60 { return "\(seconds)s" }
        if seconds < 3600 { return "\(seconds / 60)m" }
        return "\(seconds / 3600)h \(seconds / 60 % 60)m"
    }
}

/// Fills up when the assistant has a task list. Otherwise a highlight sweeps along it, since
/// there's no honest way to say how far along the work is.
struct AssistantProgressBar: View {
    let session: AssistantSession
    var height: CGFloat = 4

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(session.color.opacity(0.25))
                if let progress = session.progress {
                    // Always show a sliver, so an empty bar still looks like one.
                    Capsule().fill(session.color).frame(width: max(height * 2, width * progress))
                } else if session.state == .working {
                    TimelineView(.animation(minimumInterval: 1 / 30)) { context in
                        let time = context.date.timeIntervalSinceReferenceDate
                        let phase = time.truncatingRemainder(dividingBy: 1.8) / 1.8
                        Capsule().fill(session.color)
                            .frame(width: width * 0.3)
                            .offset(x: width * (1.3 * phase - 0.3))
                    }
                } else {
                    Capsule().fill(session.color)
                }
            }
            .clipShape(Capsule())
        }
        .frame(height: height)
        .animation(IslandMetrics.spring, value: session.progress)
        .animation(.easeOut(duration: 0.25), value: session.state)
        .accessibilityElement()
        .accessibilityLabel("\(session.provider.title) progress")
        .accessibilityValue(session.longStatus)
    }
}

/// The assistant tab: every recent session with its own bar.
struct AssistantView: View {
    @ObservedObject var assistant: AssistantActivityModel

    var body: some View {
        if assistant.sessions.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.system(size: 26, weight: .medium))
                Text("No \(assistant.provider.title) tasks")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                Text(AssistantHooks(assistant.provider).isInstalled
                     ? "Tasks you start in \(assistant.provider.tools) will show up here."
                     : "Turn on task progress in MeowMuch's settings.")
                    .font(.system(size: 11, design: .rounded))
                    .opacity(0.7)
            }
            .foregroundStyle(.white.opacity(0.6))
        } else {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(assistant.sessions) { AssistantSessionRow(session: $0) }
                }
                .padding(.vertical, 10)
            }
            .scrollIndicators(.never)
            .padding(.horizontal, 28)
            .padding(.bottom, 8)
        }
    }
}

private struct AssistantSessionRow: View {
    let session: AssistantSession

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 7) {
                Image(systemName: session.symbol)
                    .foregroundStyle(session.color)
                    .frame(width: 16)
                Text(session.title)
                    .foregroundStyle(.white)
                Spacer(minLength: 12)
                // Ticks once a second to keep the elapsed time current.
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    Text(session.longStatus)
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.6))
                }
                .fixedSize()
            }
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            AssistantProgressBar(session: session)
            Text(session.folder)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.45))
        }
        .lineLimit(1)
    }
}
