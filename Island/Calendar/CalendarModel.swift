import EventKit
import SwiftUI

struct CalendarEvent: Identifiable, Equatable {
    let id: String
    let title: String
    let start: Date
    let end: Date
    var color = Color.red
    /// The video call, if the event has one.
    var joinURL: URL?

    /// "in 4 min", "Now".
    func countdown(at now: Date) -> String {
        let seconds = start.timeIntervalSince(now)
        guard seconds > 0 else { return "Now" }
        let minutes = Int((seconds / 60).rounded(.up))
        return minutes < 60 ? "in \(minutes) min" : "in \(minutes / 60) h \(minutes % 60) min"
    }
}

/// Upcoming events from the Mac's Calendar app. It only reads them.
@MainActor
final class CalendarModel: ObservableObject {
    enum Access { case notAsked, allowed, denied }

    @Published private(set) var access = CalendarModel.currentAccess
    /// Events today and tomorrow that haven't ended, soonest first.
    @Published private(set) var events: [CalendarEvent] = []
    /// One that's about to start, shown beside the notch.
    @Published private(set) var startingSoon: CalendarEvent?

    private static let noticeBefore: TimeInterval = 5 * 60
    private static let noticeAfter: TimeInterval = 60

    private let store = EKEventStore()
    private var timer: Timer?
    private var observer: NSObjectProtocol?

    func start() {
        access = Self.currentAccess
        guard access == .allowed, timer == nil else { return }
        observer = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged, object: store, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.load() } }

        let timer = Timer(timeInterval: 20, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.load() }
        }
        timer.tolerance = 5
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        load()
    }

    func requestAccess() {
        Task {
            _ = try? await store.requestFullAccessToEvents()
            store.reset()
            start()
        }
    }

    private func load() {
        let now = Date()
        let calendar = Calendar.current
        guard let end = calendar.date(byAdding: .day, value: 2, to: calendar.startOfDay(for: now)) else { return }
        let predicate = store.predicateForEvents(withStart: now, end: end, calendars: nil)
        update(store.events(matching: predicate).compactMap(Self.convert), now: now)
    }

    /// Keeps what's still ahead and works out whether something is about to start.
    func update(_ all: [CalendarEvent], now: Date) {
        let upcoming = all.filter { $0.end > now }.sorted { $0.start < $1.start }
        if upcoming != events { events = upcoming }

        let soon = upcoming.first {
            let wait = $0.start.timeIntervalSince(now)
            return wait <= Self.noticeBefore && wait > -Self.noticeAfter
        }
        if soon != startingSoon { startingSoon = soon }
    }

    private static func convert(_ event: EKEvent) -> CalendarEvent? {
        let hasDeclined = event.attendees?.contains {
            $0.isCurrentUser && $0.participantStatus == .declined
        } ?? false
        guard !event.isAllDay, event.status != .canceled, !hasDeclined else { return nil }
        // Repeats of an event share an ID, so add the start time.
        let id = "\(event.eventIdentifier ?? event.title ?? "")@\(event.startDate.timeIntervalSince1970)"
        return CalendarEvent(
            id: id, title: event.title ?? "Untitled", start: event.startDate, end: event.endDate,
            color: event.calendar?.cgColor.map { Color(cgColor: $0) } ?? .red,
            joinURL: MeetingLink.find(in: [event.url?.absoluteString, event.location, event.notes]))
    }

    private static var currentAccess: Access {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: .allowed
        case .notDetermined: .notAsked
        default: .denied
        }
    }
}
