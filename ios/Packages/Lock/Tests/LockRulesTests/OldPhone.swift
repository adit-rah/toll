import Foundation
import Promises

@testable import LockRules

/// The lock before this one, as it leaves a phone: its file, its timers and its shield.
struct OldPhone {
  /// 11 pm to 6:50 am asleep, locked from 10:30 pm to 7:00 am, every night.
  var bed = TimeOfDay(23)
  var wake = TimeOfDay(6, 50)
  var before = 30
  var after = 10
  /// How many daytime blocks, each an hour from 9 am on.
  var days = 0
  /// What a test changes in the file.
  var change: (inout [String: Any]) -> Void = { _ in }

  static func text(_ date: Date) -> String { date.ISO8601Format() }

  /// 11 pm is "23:00".
  static func clock(_ time: TimeOfDay) -> String {
    let digits = time.digits
    return "\(digits.prefix(2)):\(digits.suffix(2))"
  }

  func block(_ id: String, _ kind: String, _ from: TimeOfDay, _ to: TimeOfDay, _ apps: Data)
    -> [String: Any]
  {
    [
      "id": id, "kind": kind, "name": id.capitalized, "apps": apps.base64EncodedString(),
      "appCount": 4, "categoryCount": 1, "isOn": true,
      "pauses": ["weekly": 4, "waitSeconds": 60, "minutes": 10],
      "schedule": [
        "rules": [
          [
            "days": [1, 2, 3, 4, 5, 6, 7],
            "window": ["start": Self.clock(from), "end": Self.clock(to)],
          ]
        ]
      ],
    ]
  }

  /// `end` is when the lock that's on ends, if one is.
  func file(until end: Date?, setUp: Date) throws -> Data {
    var blocks = [block("sleep", "sleep", bed, wake, Data([1]))]
    for day in 0..<days {
      blocks.append(
        block("day\(day)", "study", .init(9 + day), .init(10 + day), Data([2, UInt8(day)])))
    }
    var all: [String: Any] = [
      "schema": 15, "minReader": 4, "blocks": blocks, "location": "places",
      "gap": ["minutes": before], "after": ["minutes": after], "screenTimeAllowed": true,
      "setupFinishedAt": Self.text(setUp),
      "runtime": ["active": end.map { ["sleep": Self.text($0)] } ?? [:]],
    ]
    change(&all)
    return try JSONSerialization.data(withJSONObject: all)
  }

  /// Every timer the old lock asked iPhone for.
  var timers: [LockTimer] {
    var hours = [(bed.adding(-before), wake.adding(after))]
    for day in 0..<days { hours.append((TimeOfDay(9 + day), TimeOfDay(10 + day))) }
    let names =
      hours.flatMap { from, to in
        [
          "w.\(from.digits)-\(to.digits)",
          "s.\(to.adding(1).digits)-\(to.adding(121).digits)",
        ]
      } + ["t.1201-1216"]
    return names.compactMap { OldTimers.timer($0, for: LockBook()) }
  }

  /// Leaves it on this phone as it would be at this moment.
  func leave(on lived: Lived, setUp: Date) throws {
    let from = bed.adding(-before)
    let to = wake.adding(after)
    let night = Night(containing: lived.now, in: lived.calendar)
    let on = [night, night.adding(-1, in: lived.calendar)].compactMap {
      $0.span(lock: from, unlock: to, in: lived.calendar)
    }.first { $0.contains(lived.now) }
    lived.phone.oldFile = try file(until: on?.unlock, setUp: setUp)
    lived.phone.saved = .old
    lived.phone.oldShut = on != nil
    for timer in timers {
      lived.phone.timers[timer.name] = FakePhone.Set(
        timer: timer, since: setUp, began: timer.began(at: lived.now, in: lived.calendar))
    }
  }
}

extension Lived {
  /// The new version arrives at this moment, and nothing has run yet.
  static func updated(_ day: Int, _ hour: Int, _ minute: Int = 0, _ old: OldPhone = OldPhone())
    throws -> Lived
  {
    let lived = Lived()
    try lived.go(day, hour, minute)
    try old.leave(on: lived, setUp: try lived.date(1, 12))
    lived.phone.watch()
    return lived
  }

  var hasOldTimers: Bool {
    phone.timers.keys.contains { ["w", "s", "t"].contains($0.prefix { $0 != "." }) }
  }
}
