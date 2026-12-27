import Foundation
import Promises

/// Tomorrow's tasks. What one says is theirs: it's kept and shown, and never looked into.
enum Tasks {
  /// Written one evening, they last to the end of the next day.
  static func current(_ tasks: [TomorrowsTask], _ now: Snapshot) -> [TomorrowsTask] {
    tasks.filter { task in
      guard let day = day(after: task.night, now.calendar) else { return true }
      return now.calendar.startOfDay(for: now.now) <= day
    }
  }

  private static func day(after night: Night, _ calendar: Calendar) -> Date? {
    calendar.date(from: DateComponents(year: night.year, month: night.month, day: night.day))
      .flatMap { calendar.date(byAdding: .day, value: 1, to: $0) }
  }

  /// A reminder's time is on the day the task is for.
  static func reminderDate(_ task: TomorrowsTask, _ calendar: Calendar) -> Date? {
    guard let time = task.time, let day = day(after: task.night, calendar) else { return nil }
    return calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: day)
  }

  /// A new one, or new words for one there is. Empty words change nothing.
  static func save(_ id: UUID, _ text: String, in tasks: inout [TomorrowsTask], night: Night)
    -> Bool
  {
    let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { return false }
    if change(id, in: &tasks, { $0.text = text }) { return true }
    tasks.append(TomorrowsTask(id: id, text: text, night: night))
    return true
  }

  static func change(
    _ id: UUID, in tasks: inout [TomorrowsTask], _ edit: (inout TomorrowsTask) -> Void
  ) -> Bool {
    guard let index = tasks.firstIndex(where: { $0.id == id }) else { return false }
    edit(&tasks[index])
    return true
  }
}
