#if canImport(EventKit)
  import EventKit
  import Foundation
  import TheDay

  /// iPhone's calendars. An event leaves here as two times: its title, its guests and its place are
  /// never read.
  @MainActor public final class PhoneCalendar {
    private let store = EKEventStore()

    public init() {}

    /// Nil before iPhone has asked.
    public var allowed: Bool? {
      switch EKEventStore.authorizationStatus(for: .event) {
      case .notDetermined: nil
      case .fullAccess: true
      default: false
      }
    }

    /// iPhone has no question for times alone, so this asks for all of it.
    public func ask() async -> Bool {
      (try? await store.requestFullAccessToEvents()) ?? false
    }

    public func calendars() -> [NamedCalendar] {
      guard allowed == true else { return [] }
      return store.calendars(for: .event).map {
        NamedCalendar(id: $0.calendarIdentifier, name: $0.title)
      }
    }

    /// The day's events in that one calendar. Not those that last all day, or that they called off.
    public func busy(in id: String, _ day: DateInterval) -> [DateInterval] {
      guard allowed == true, let calendar = store.calendar(withIdentifier: id) else { return [] }
      let asked = store.predicateForEvents(
        withStart: day.start, end: day.end, calendars: [calendar])
      return store.events(matching: asked).compactMap { event in
        guard !event.isAllDay, event.status != .canceled, let start = event.startDate,
          let end = event.endDate, start < end
        else { return nil }
        return DateInterval(start: start, end: end)
      }
    }
  }
#endif
