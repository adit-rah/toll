import Foundation
import Pages
import Promises

/// What free time and tomorrow's tasks put on the home screen.
extension Screen {
  /// "Add free time" and "End free time", side by side. False when there's none to end.
  mutating func freeTimeButtons() -> Bool {
    guard let free = now.freeTime, free.start <= now.now, now.now < free.end else { return false }
    let end = button("end-free", words.endFreeTime, .outline)
    let lock = now.lock.span?.lock ?? .distantPast
    // Only offered while the shortest choice still ends by the lock.
    if free.end.addingTimeInterval(Double(Numbers.shortestAddMinutes) * 60) <= lock {
      main = button("add-free", words.addFreeTime)
      others = [end]
      beside = true
    } else {
      others = [end]
    }
    return true
  }

  /// What was written for today, from when its night is over.
  var tasksForToday: [TomorrowsTask] {
    now.tasks.filter { task in
      let written = task.night
      guard
        written.adding(1, in: now.calendar)
          .date(at: TimeOfDay(12), in: now.calendar)
          .map({ now.calendar.isDate($0, inSameDayAs: now.now) }) == true
      else { return false }
      let over = usualUnlock(of: written) ?? now.onDate(of: now.now, hour: Numbers.tasksFromHour)
      return over.map { $0 <= now.now } == true
    }
  }

  mutating func todaysTasks() {
    let today = tasksForToday
    guard !today.isEmpty else { return }
    let rows = today.prefix(Numbers.tasksShown).map { task in
      Row("task.\(task.id.uuidString)", Phrase(task.text), end: .tick(task.done))
    }
    parts.append(.heading(words.today))
    parts.append(.rows(rows))
    // From noon it's the evening that's ahead, so "tomorrow" means the next day.
    if now.hour(of: now.now) >= 12, today.contains(where: { !$0.done }) {
      parts.append(.button(button("keep-tasks", words.keepForTomorrow, .words)))
    }
  }
}
