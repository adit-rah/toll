import Foundation
import Pages
import Promises

/// Reads the lock times on a page the way someone would, from its words alone.
enum Clock {
  /// What a page said: a time, and the evenings it was for, 1 is Sunday.
  struct Named {
    var page: PageID
    var words: String
    var lock: TimeOfDay
    var unlock: TimeOfDay?
    var evenings: [Int]

    func only(_ some: ClosedRange<Int>) -> Self {
      var fewer = self
      fewer.evenings = evenings.filter(some.contains)
      return fewer
    }
  }

  static func times(_ said: String) -> [TimeOfDay] {
    said.replacingOccurrences(of: "\u{a0}", with: " ")
      .matches(of: /(\d{1,2}):(\d{2}) (am|pm)|midnight|noon/).map { match in
        guard let hour = match.1.flatMap({ Int($0) }), let minute = match.2.flatMap({ Int($0) })
        else { return TimeOfDay(match.0 == "noon" ? 12 : 0) }
        return TimeOfDay(hour % 12 + (match.3 == "pm" ? 12 : 0), minute)
      }
  }

  /// "11:10 pm to 7:00 am".
  static func hours(_ said: String) -> UsualHours.Hours? {
    let both = times(said)
    return both.count == 2 ? .init(lock: both[0], unlock: both[1]) : nil
  }

  /// The hours of all seven evenings, as the page before "Start" gives them.
  static func nights(_ page: Page) -> [Int: UsualHours.Hours] {
    var nights: [Int: UsualHours.Hours] = [:]
    for part in page.parts {
      switch part {
      case .bigTime(let above, let value, _, _, _):
        guard let set = hours(value.text) else { continue }
        let isWeekend = above.text == "Friday and Saturday"
        for evening in isWeekend ? 6...7 : 1...7 { nights[evening] = set }
      case .rows(let rows):
        for row in rows where row.id.hasPrefix("night-") {
          if case .nothing(let said?) = row.end, let evening = Int(row.id.dropFirst(6)) {
            nights[evening] = hours(said.text)
          }
        }
      default: break
      }
    }
    return nights
  }

  /// Every sentence with a lock time in it, and the hours of a lock they set themselves. "30 minutes
  /// before" is a time too: it's counted from the one above it.
  static func named(on page: Page) -> [Named] {
    var found: [Named] = []
    var evenings = Array(1...7)
    var asleep: [(evenings: [Int], time: TimeOfDay)] = []
    func hear(_ words: String) {
      guard words.contains("lock") else { return }
      if let time = times(words).first {
        found.append(.init(page: page.id, words: words, lock: time, evenings: evenings))
      } else if words.contains("minutes before") {
        found += asleep.map {
          .init(page: page.id, words: words, lock: $0.time.adding(-30), evenings: $0.evenings)
        }
      }
    }
    for part in page.parts {
      switch part {
      case .heading(let words):
        evenings = words.text == "Friday and Saturday" ? [6, 7] : Array(1...5)
      case .steppers(let some):
        let shown = some.compactMap { times($0.value.text).first }
        if some.first?.id.hasSuffix("lock") == true {
          found.append(
            .init(
              page: page.id, words: "\(shown)", lock: shown[0], unlock: shown[1],
              evenings: evenings))
        } else if some.first?.id.hasSuffix("asleep") == true {
          asleep.append((evenings, shown[0]))
        }
      case .note(let words), .factLine(let words), .words(let words): hear(words.text)
      case .rows(let rows):
        for row in rows where row.id.hasPrefix("evening-") {
          if case .opens(let said?) = row.end, let evening = Int(row.id.dropFirst(8)),
            let set = hours(said.text)
          {
            found.append(
              .init(
                page: page.id, words: said.text, lock: set.lock, unlock: set.unlock,
                evenings: [evening]))
          }
        }
      default: break
      }
    }
    if let lead = page.lead?.text { hear(lead) }
    return found
  }
}
