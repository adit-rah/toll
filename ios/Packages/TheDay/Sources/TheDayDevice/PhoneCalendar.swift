#if canImport(EventKit)
  import EventKit
  import Foundation
  import TheDay

  /// iPhone's calendars. An event leaves here as two times: its title, its guests and its place are
  /// never read.
  @MainActor final class PhoneCalendar {
    /// Made when it's first read, which is never for someone who doesn't share their calendar.
    private lazy var store = EKEventStore()
    /// What iPhone said when it was last asked. It takes its time over that, and every page wants to know.
    private var said: Bool??

    /// Nil before iPhone has asked.
    var allowed: Bool? {
      if let said { return said }
      let now = Self.allowedNow
      said = .some(now)
      return now
    }

    func readAhead() async {
      let now = await withCheckedContinuation { waits in
        Self.line.async { waits.resume(returning: Self.allowedNow) }
      }
      said = .some(now)
    }

    func busyAhead(_ span: DateInterval) async -> [DateInterval] {
      guard allowed == true else { return [] }
      return await withCheckedContinuation { waits in
        // A store of its own: the other is the drawing thread's.
        Self.line.async { waits.resume(returning: Self.times(span, in: nil, of: EKEventStore())) }
      }
    }

    /// Swift's own threads mustn't wait for iPhone.
    private static let line = DispatchQueue(label: "their calendar", qos: .userInitiated)
    private nonisolated static var allowedNow: Bool? {
      switch EKEventStore.authorizationStatus(for: .event) {
      case .notDetermined: nil
      case .fullAccess: true
      default: false
      }
    }

    /// iPhone has no question for times alone, so this asks for all of it.
    func ask() async -> Bool {
      let isAllowed = (try? await store.requestFullAccessToEvents()) ?? false
      await readAhead()
      return isAllowed
    }

    func calendars() -> [NamedCalendar] {
      guard allowed == true else { return [] }
      return store.calendars(for: .event).map {
        NamedCalendar(id: $0.calendarIdentifier, name: $0.title)
      }
    }

    /// The day's events in that one calendar. Not those that last all day, or that they called off.
    func busy(in id: String, _ day: DateInterval) -> [DateInterval] {
      guard allowed == true, let calendar = store.calendar(withIdentifier: id) else { return [] }
      return times(day, in: [calendar])
    }

    func busy(_ span: DateInterval) -> [DateInterval] {
      guard allowed == true else { return [] }
      return times(span, in: nil)
    }

    private func times(_ span: DateInterval, in calendars: [EKCalendar]?) -> [DateInterval] {
      Self.times(span, in: calendars, of: store)
    }

    private nonisolated static func times(
      _ span: DateInterval, in calendars: [EKCalendar]?, of store: EKEventStore
    ) -> [DateInterval] {
      let asked = store.predicateForEvents(
        withStart: span.start, end: span.end, calendars: calendars)
      return store.events(matching: asked).compactMap { event in
        guard !event.isAllDay, event.status != .canceled, let start = event.startDate,
          let end = event.endDate, start < end
        else { return nil }
        return DateInterval(start: start, end: end)
      }
    }
  }
#endif
