import Foundation
import Promises
import Testing

@testable import EarlierFiles

/// Who the new lock starts for, when more than one thing kept the earlier one from locking.
struct BreakerTests {
  typealias S = Samples

  /// It was off for a week, and its free nights ran out meanwhile. After that week it still didn't
  /// lock, so nothing may start by itself then.
  @Test func anOffWithAnEndDoesntHideThatItHadStopped() throws {
    func app(_ until: String?) throws -> EarlierApp {
      try S.changed("v15") {
        $0["trial"] = ["entitled": false]
        var off = ["since": "2026-11-17T15:00:00Z"]
        off["until"] = until
        $0["offs"] = [off]
      }
    }
    let now = S.date(20, 15)
    let week = try app("2026-11-24T07:00:00Z")
    #expect(week.handOver(at: now, in: S.calendar).paused == .init(from: now, until: nil))
    let later = S.date(25, 15)
    #expect(week.handOver(at: later, in: S.calendar).paused == .init(from: later, until: nil))
  }

  /// Whatever waited, reading and handing over at any minute never locks within hours that are on.
  @Test(arguments: ["v3", "v8", "v12", "v15"]) func neverInTheMiddle(_ name: String) throws {
    let app = try S.app(name)
    let hours = S.hours(name)
    for minute in stride(from: 0, to: 3 * 1440, by: 5) {
      let now = S.date(16, 0).addingTimeInterval(Double(minute * 60))
      let clock = minute % 1440
      let isOn = clock >= hours.lock.minutes || clock < hours.unlock.minutes
      let paused = app.handOver(at: now, in: S.calendar).paused
      #expect((paused != nil) == isOn, "\(name) \(clock)")
      if let until = paused?.until {
        #expect(S.calendar.component(.hour, from: until) == hours.unlock.minutes / 60)
        #expect(until > now && until.timeIntervalSince(now) < 86_400)
      }
    }
  }

  /// The phone was off when the free nights ran out, so the earlier app never wrote it down.
  @Test func freeNightsThatRanOutUnseenAreOver() throws {
    func app(_ change: (inout [String: Any]) -> Void = { _ in }) throws -> EarlierApp {
      try S.changed("v9") {
        var trial = $0["trial"] as? [String: Any] ?? [:]
        change(&trial)
        $0["trial"] = trial
      }
    }
    func isOver(_ app: EarlierApp, _ now: Date) -> Bool {
      let paused = app.handOver(at: now, in: S.calendar).paused
      return paused != nil && paused?.until == nil
    }
    // Seven nights from the evening of 17 November end on the 24th at 7:20 am.
    #expect(try !isOver(app(), S.date(24, 7, 15)))
    #expect(try isOver(app(), S.date(24, 7, 20)))
    #expect(try isOver(app(), S.date(29, 23)))
    #expect(try !isOver(app { $0["skipped"] = ["2026-11-18"] }, S.date(24, 12)))
    #expect(try isOver(app { $0["skipped"] = ["2026-11-18"] }, S.date(25, 12)))
    #expect(try !isOver(app { $0["purchased"] = true }, S.date(29, 12)))
    #expect(try isOver(app { $0["ended"] = "2026-11-20T07:00:00Z" }, S.date(20, 12)))
    let monthly = ["ended": "2026-11-28T09:00:00Z"]
    #expect(try !isOver(app { $0["subscription"] = monthly }, S.date(27, 12)))
    #expect(try isOver(app { $0["subscription"] = monthly }, S.date(28, 12)))
  }

  @Test func aSwitchThatsOffHasNoEnd() throws {
    let app = try S.changed("v15") {
      var locks = $0["blocks"] as? [[String: Any]] ?? []
      locks[0]["isOn"] = false
      $0["blocks"] = locks
      $0["pending"] = nil
      $0["offs"] = [["since": "2026-11-17T15:00:00Z", "until": "2026-11-20T07:00:00Z"]]
    }
    for now in [S.date(18, 15), S.date(21, 15)] {
      #expect(app.handOver(at: now, in: S.calendar).paused == .init(from: now, until: nil))
    }
  }
}
