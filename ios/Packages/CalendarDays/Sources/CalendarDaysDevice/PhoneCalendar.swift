#if canImport(EventKit)
  import CalendarDays
  import EventKit
  import Foundation

  /// iPhone's calendar, read for start and end times and nothing else.
  public struct PhoneCalendar {
    private let store = EKEventStore()

    public init() {}

    public var allowed: Bool? {
      switch EKEventStore.authorizationStatus(for: .event) {
      case .notDetermined: nil
      case .fullAccess: true
      default: false
      }
    }

    public func ask() async -> Bool {
      (try? await store.requestFullAccessToEvents()) ?? false
    }

    /// Nil when the calendar can't be read. What was cancelled or turned down isn't happening.
    public func times(at now: Date, in calendar: Calendar) -> EventTimes? {
      guard allowed == true, let asked = EventTimes.asked(at: now, in: calendar) else { return nil }
      let found = store.predicateForEvents(withStart: asked.start, end: asked.end, calendars: nil)
      let events: [EventTime] = store.events(matching: found).compactMap { event in
        guard event.status != .canceled,
          event.attendees?.first(where: \.isCurrentUser)?.participantStatus != .declined,
          let start = event.startDate, let end = event.endDate
        else { return nil }
        return EventTime(start: start, end: end, allDay: event.isAllDay)
      }
      return EventTimes(of: events, at: now, in: calendar)
    }
  }
#endif
