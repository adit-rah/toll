import Foundation
import Pages
import Promises
import Words

extension Screen {
  /// Said once, on the Monday, about the week the calendar shows as full.
  mutating func fullWeek() {
    guard now.calendar.component(.weekday, from: now.now) == Numbers.monday,
      let until = now.facts.value(.fullWeek, at: now.now),
      let days = now.facts.value(.fullWeekDays, at: now.now),
      now.own[.saidWeek] != until
    else { return }
    parts.append(.card(Card(title: words.aFullWeek, detail: words.longDays(days))))
    parts.append(.button(PageButton("week-ok", words.ok, .outline)))
    parts.append(.button(PageButton("week-dont-wait", words.dontWait, .outline)))
  }
}

extension Home {
  static func saidWeek(_ now: Snapshot) -> [PageStep] {
    guard let until = now.facts.value(.fullWeek, at: now.now),
      let command = try? OwnCommand("calendarSaid", until)
    else { return [] }
    return [.send(.own(command))]
  }
}

/// The name the part that keeps it writes under.
extension OwnKey where Value == Night {
  fileprivate static var saidWeek: Self { .init("calendarSaidWeek") }
}
