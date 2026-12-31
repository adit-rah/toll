import Foundation
import Pages
import Promises
import Words

/// What the day's lines open: today's tasks, and a week the calendar shows as full.
extension TonightSheets {
  static func todaysTasks(_ now: Snapshot, _ words: TonightWords) -> Page {
    let today = now.lock.isNight ? [] : now.tasksForToday
    guard !today.isEmpty else { return said(.todaysTasks, words.nothingForToday, nil, words) }
    let rows = today.map { task in
      Row("task.\(task.id.uuidString)", Phrase(task.text), end: .tick(task.done))
    }
    // From noon it's the evening that's ahead, so "tomorrow" means the next day.
    let mayKeep = now.hour(of: now.now) >= 12 && today.contains { !$0.done }
    return Page(
      .todaysTasks, .list, wayOut: .back, title: words.today, parts: [.rows(rows)],
      others: mayKeep ? [PageButton("keep-tasks", words.keepForTomorrow, .outline)] : [])
  }

  static func fullWeek(_ now: Snapshot, _ words: TonightWords) -> Page {
    guard let days = now.fullWeekToSay else {
      return said(.fullWeek, words.aFullWeek, nil, words)
    }
    return Page(
      .fullWeek, .above, wayOut: .back, title: words.aFullWeek, lead: words.longDays(days),
      main: PageButton("week-ok", words.ok, .main),
      others: [PageButton("week-dont-wait", words.dontWait, .outline)])
  }

  static func saidWeek(_ now: Snapshot) -> [PageStep] {
    guard let until = now.facts.value(.fullWeek, at: now.now),
      let command = try? OwnCommand("calendarSaid", until)
    else { return [] }
    return [.send(.own(command))]
  }
}

extension Snapshot {
  /// How many long days, said once, on the Monday, until it's put away.
  var fullWeekToSay: Int? {
    guard calendar.component(.weekday, from: now) == Numbers.monday, !lock.isNight,
      let until = facts.value(.fullWeek, at: now), own[.saidWeek] != until
    else { return nil }
    return facts.value(.fullWeekDays, at: now)
  }
}

/// The name the part that keeps it writes under.
extension OwnKey where Value == Night {
  fileprivate static var saidWeek: Self { .init("calendarSaidWeek") }
}
