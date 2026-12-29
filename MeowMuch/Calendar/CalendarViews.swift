import SwiftUI

/// The Calendar tab: what's coming up today and tomorrow.
struct CalendarView: View {
    @ObservedObject var calendar: CalendarModel

    var body: some View {
        switch calendar.access {
        case .notAsked:
            TabMessage(
                symbol: "calendar", title: "See what's next",
                detail: "MeowMuch can show events from the Calendar app, with a button to join calls.",
                buttonTitle: "Allow calendar access", action: calendar.requestAccess)
        case .denied:
            TabMessage(
                symbol: "lock.fill", title: "MeowMuch can't see your calendar",
                detail: "Turn on full access in Privacy & Security › Calendars, then reopen MeowMuch.",
                buttonTitle: "Open System Settings") { SystemSettings.open("Privacy_Calendars") }
        case .allowed where calendar.events.isEmpty:
            TabMessage(
                symbol: "calendar", title: "Nothing coming up",
                detail: "Events for today and tomorrow in the Calendar app show up here.")
        case .allowed:
            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(calendar.events) { EventRow(event: $0) }
                }
                .padding(.vertical, 10)
            }
            .scrollIndicators(.never)
            .padding(.horizontal, 28)
            .padding(.bottom, 8)
        }
    }
}

private struct EventRow: View {
    let event: CalendarEvent

    var body: some View {
        HStack(spacing: 10) {
            Capsule().fill(event.color).frame(width: 4, height: 30)
            VStack(alignment: .leading, spacing: 1) {
                Text(event.title)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                TimelineView(.periodic(from: .now, by: 10)) { context in
                    Text("\(day)\(event.start.formatted(date: .omitted, time: .shortened)) · \(status(at: context.date))")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.6))
                }
            }
            .lineLimit(1)
            Spacer(minLength: 8)
            if let url = event.joinURL {
                PillButton(title: "Join \(MeetingLink.service(for: url) ?? "call")", color: .green) {
                    NSWorkspace.shared.open(url)
                }
                .fixedSize()
            }
        }
    }

    private var day: String { Calendar.current.isDateInToday(event.start) ? "" : event.start.formatted(.dateTime.weekday(.wide)) + ", " }

    private func status(at now: Date) -> String {
        if event.start <= now { return "ends \(event.end.formatted(date: .omitted, time: .shortened))" }
        return event.countdown(at: now)
    }
}
