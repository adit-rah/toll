#if os(iOS)
  import EventKit
  import Evening
  import Foundation

  /// Writes a task with a time into iPhone's Reminders, in the list new ones go to.
  public struct PhoneReminders: Reminders {
    public init() {}

    /// Nil until they've been asked.
    public static var allowed: Bool? {
      switch EKEventStore.authorizationStatus(for: .reminder) {
      case .fullAccess: true
      case .denied, .restricted, .writeOnly: false
      default: nil
      }
    }

    public static func ask() async -> Bool {
      (try? await EKEventStore().requestFullAccessToReminders()) == true
    }

    public func add(_ text: String, at date: Date) async -> String? {
      let store = EKEventStore()
      guard (try? await store.requestFullAccessToReminders()) == true,
        let list = store.defaultCalendarForNewReminders()
      else { return nil }
      let reminder = EKReminder(eventStore: store)
      reminder.title = text
      reminder.calendar = list
      reminder.dueDateComponents = Calendar.current.dateComponents(
        [.year, .month, .day, .hour, .minute], from: date)
      reminder.addAlarm(EKAlarm(absoluteDate: date))
      guard (try? store.save(reminder, commit: true)) != nil else { return nil }
      return reminder.calendarItemIdentifier
    }

    public func remove(_ id: String) async {
      let store = EKEventStore()
      guard (try? await store.requestFullAccessToReminders()) == true,
        let reminder = store.calendarItem(withIdentifier: id) as? EKReminder
      else { return }
      try? store.remove(reminder, commit: true)
    }
  }
#endif
