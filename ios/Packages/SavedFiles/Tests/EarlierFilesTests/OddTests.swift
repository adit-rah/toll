import Foundation
import Promises
import Testing

@testable import EarlierFiles

/// Phones that weren't like the samples.
struct OddTests {
  typealias S = Samples

  @Test func nothingStartsForSomeoneItHadStoppedLocking() throws {
    let ranOut = try S.changed("v15") {
      $0["trial"] = ["entitled": false]
      $0["runtime"] = [String: Any]()
    }
    let hand = ranOut.handOver(at: S.date(18, 15), in: S.calendar)
    #expect(hand.night == nil)
    #expect(hand.paused == .init(from: S.date(18, 15), until: nil))
    // Nothing they chose is lost.
    #expect(hand.chosen.usual != nil && hand.chosen.apps.data == Data([1]))
  }

  @Test func turnedOffStaysOffUntilThen() throws {
    func off(_ until: String?) throws -> EarlierApp {
      try S.changed("v15") {
        var off = ["since": "2026-11-17T15:00:00Z"]
        off["until"] = until
        $0["offs"] = [off]
      }
    }
    let week = try off("2026-11-24T07:00:00Z")
    let hand = week.handOver(at: S.date(17, 23, 30), in: S.calendar)
    #expect(hand.night == nil)
    #expect(hand.paused == .init(from: S.date(17, 15), until: S.date(24, 7)))
    #expect(week.handOver(at: S.date(24, 8), in: S.calendar).paused == nil)
    #expect(try off(nil).handOver(at: S.date(28, 8), in: S.calendar).paused?.until == nil)
  }

  @Test func aLockTheyEndedStaysEnded() throws {
    let hand = try S.app("v15").handOver(at: S.date(17, 23, 30), in: S.calendar, wasEnded: true)
    #expect(hand.night == nil && hand.opened == nil)
    #expect(hand.paused == .init(from: S.date(17, 23, 30), until: nil))
  }

  /// Bed at 12:30 am after a Thursday was kept as Thursday until version 13, and as Friday from it on.
  @Test func aBedtimeAfterMidnightStaysOnItsOwnNight() throws {
    func app(_ version: String, _ days: [Int]) throws -> EarlierApp {
      try S.changed(version) {
        $0["pending"] = nil
        $0["blocks"] = [
          [
            "id": "sleep", "kind": "sleep", "apps": "AQ==",
            "schedule": ["rules": [["days": days, "window": ["start": "00:10", "end": "08:00"]]]],
          ] as [String: Any]
        ]
        $0["gap"] = ["minutes": 15]
        $0["after"] = nil
        $0["timing"] = nil
        $0["runtime"] = nil
      }
    }
    let hours = UsualHours.Hours(lock: TimeOfDay(23, 55), unlock: TimeOfDay(8))
    for app in [try app("v12", [4]), try app("v13", [5])] {
      // Thursday is 5.
      #expect(app.chosen.usual == UsualHours(byWeekday: [5: hours]))
    }
    let every = UsualHours(every: hours)
    #expect(try app("v12", Array(1...7)).chosen.usual == every)
    #expect(try app("v13", Array(1...7)).chosen.usual == every)
  }

  @Test func sleepInTheDayComesOver() throws {
    let app = try S.changed("v15") {
      $0["pending"] = nil
      $0["blocks"] = [
        [
          "id": "sleep", "kind": "sleep", "apps": "AQ==", "appCount": 1,
          "schedule": ["rules": [["days": [2], "window": ["start": "08:00", "end": "15:00"]]]],
        ] as [String: Any]
      ]
      $0["runtime"] = ["active": ["sleep": "2026-11-17T15:10:00Z"]]
      $0["gap"] = ["minutes": 15]
      $0["timing"] = nil
    }
    // Tuesday morning belongs to Monday's evening.
    #expect(app.chosen.usual?.byWeekday.keys.sorted() == [2])
    let hand = app.handOver(at: S.date(17, 10), in: S.calendar)
    #expect(hand.night?.night == Night(year: 2026, month: 11, day: 16))
    #expect(hand.night?.span == Span(lock: S.date(17, 7, 45), unlock: S.date(17, 15, 10)))
  }

  @Test func aLockOfTheDayWithTheSameAppsStaysOn() throws {
    let app = try S.changed("v15") {
      var locks = $0["blocks"] as? [[String: Any]] ?? []
      locks[1]["apps"] = "AQ=="
      $0["blocks"] = locks
      $0["pending"] = nil
      $0["runtime"] = ["active": ["study": "2026-11-17T17:00:00Z"]]
    }
    #expect(app.chosen.daytime.first?.on == true && app.chosen.daytimeApps.isEmpty)
    let hand = app.handOver(at: S.date(17, 12), in: S.calendar)
    #expect(hand.night == nil)
    #expect(
      hand.daytimeOn == [
        .init(id: S.study, span: Span(lock: S.date(17, 9), unlock: S.date(17, 17)))
      ])
  }

  @Test func aLockThatNeverKnewItsPlaceDoesntStartEverywhere() throws {
    let app = try S.changed("v15") {
      var locks = $0["blocks"] as? [[String: Any]] ?? []
      locks[1]["apps"] = "AQ=="
      locks[1]["onlyAtPlace"] = true
      $0["blocks"] = locks
      $0["location"] = "scheduleOnly"
    }
    #expect(app.chosen.daytime.first?.on == false)
    // The night locks by its hours, wherever they are.
    #expect(!app.chosen.rules.onlyAtHome)
  }

  @Test func oneOddValueCostsOnlyItself() throws {
    let app = try S.changed("v15") {
      $0["places"] = [["id": "home"], 7]
      $0["supplies"] = "x"
      $0["door"] = ["openedAt": 3]
      $0["blocks"] = ($0["blocks"] as? [Any] ?? []) + ["junk", ["id": "x"]]
      $0["gap"] = NSNull()
    }
    #expect(app.isSetUp && app.chosen.places.isEmpty)
    #expect(app.chosen.usual?.byWeekday[1]?.lock == TimeOfDay(22, 30))
    #expect(app.chosen.apps.data == Data([1]))
  }

  @Test func halfAFileSaysNothing() throws {
    let whole = try S.data("v15")
    for end in stride(from: 0, to: whole.count - 1, by: 97) {
      #expect(EarlierReading(whole.prefix(end)) == .unreadable)
    }
    #expect(EarlierReading(Data("[]".utf8)) == .unreadable)
    #expect(EarlierReading(Data("{}".utf8)) != .unreadable)
  }

  @Test func aNewerFileIsStillRead() throws {
    let app = try S.changed("v15") {
      $0["schema"] = 16
      $0["minReader"] = 16
    }
    #expect(app.isNewer && app.isSetUp && app.chosen.usual != nil)
  }

  @Test func theSameNameAlwaysGivesTheSameId() {
    #expect(UUID(earlier: "home").uuidString == "6E9D6F7E-CC1B-2D40-5E14-72BFAFAF5BE4")
    let id = "0B5E1F7A-1111-4222-8333-444455556666"
    #expect(UUID(earlier: id).uuidString == id)
  }
}
