import Foundation
import Promises

/// `windows.json`, the old lock's hours in a file of their own: the only one that opens before the
/// phone's first unlock after a restart.
public enum OldHours {
  private struct Contents: Decodable {
    struct Hours: Decodable {
      var start: String
      var end: String
    }
    struct Rule: Decodable {
      /// Monday is 1 and Sunday 7: the day each starts on.
      var days: [Int]
      var window: Hours
    }
    var windows: [Hours]
    var rules: [Rule]?
    /// The end of a lock from another time zone.
    var hold: Date?
  }

  /// Until when apps may be locked now, which is long over when nothing is on. Nil when the file can't
  /// say, and then nothing opens.
  public static func spare(_ data: Data, at now: Date, in calendar: Calendar) -> LockSpare? {
    guard let all = try? JSONDecoder().decode(Contents.self, from: data) else { return nil }
    let rules = all.rules ?? all.windows.map { .init(days: Array(1...7), window: $0) }
    var ends: [Date] = [all.hold].compactMap { $0 }.filter { $0 > now }
    let tonight = Night(containing: now, in: calendar)
    for rule in rules {
      guard let from = TimeOfDay(clock: rule.window.start),
        let to = TimeOfDay(clock: rule.window.end)
      else { return nil }
      for night in [tonight, tonight.adding(-1, in: calendar)] {
        guard let span = night.span(lock: from, unlock: to, in: calendar), span.contains(now),
          rule.days.contains((calendar.component(.weekday, from: span.lock) + 5) % 7 + 1)
        else { continue }
        ends.append(span.unlock)
      }
    }
    return LockSpare(until: ends.max() ?? .distantPast)
  }
}

extension TimeOfDay {
  /// "22:30".
  init?(clock: String) {
    let parts = clock.split(separator: ":").compactMap { Int($0) }
    guard parts.count == 2, (0..<24).contains(parts[0]), (0..<60).contains(parts[1]) else {
      return nil
    }
    self.init(parts[0], parts[1])
  }
}
