import Foundation
import Promises
import Testing

@testable import EarlierFiles

/// Phones that weren't like the samples.
struct OddTests {
  typealias S = Samples

  private static func night(_ days: [Int], _ start: String, _ end: String) -> [String: Any] {
    [
      "id": "sleep", "kind": "sleep", "apps": "AQ==", "appCount": 1,
      "schedule": ["rules": [["days": days, "window": ["start": start, "end": end]]]],
    ]
  }

  private static func only(
    _ start: String, _ end: String, days: [Int] = Array(1...7), version: String = "v15",
    _ change: (inout [String: Any]) -> Void = { _ in }
  ) throws -> EarlierApp {
    try S.changed(version) {
      $0["blocks"] = [night(days, start, end)]
      for key in ["pending", "gap", "after"] { $0[key] = nil }
      change(&$0)
    }
  }

  // MARK: It wasn't locking

  @Test func nothingStartsForSomeoneItHadStoppedLocking() throws {
    let ranOut = try S.changed("v15") { $0["trial"] = ["entitled": false] }
    let turnedOff = try S.changed("v15") {
      var locks = $0["blocks"] as? [[String: Any]] ?? []
      locks[0]["isOn"] = false
      $0["blocks"] = locks
      $0["pending"] = nil
    }
    for app in [ranOut, turnedOff] {
      for now in [S.date(18, 15), S.date(18, 23, 30)] {
        let hand = app.handOver(at: now, in: S.calendar)
        #expect(hand.paused == .init(from: now, until: nil))
        // Nothing they chose is lost.
        #expect(hand.chosen.usual != nil && hand.chosen.apps.data == Data([1]))
      }
    }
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
    let now = S.date(17, 23, 30)
    #expect(
      week.handOver(at: now, in: S.calendar).paused == .init(from: now, until: S.date(24, 7)))
    #expect(week.handOver(at: S.date(24, 8), in: S.calendar).paused == nil)
    #expect(try off(nil).handOver(at: S.date(28, 8), in: S.calendar).paused?.until == nil)
    #expect(try off(nil).handOver(at: S.date(28, 8), in: S.calendar).paused != nil)
    // Off until 1 am in a night's hours: nothing locks before the next lock time.
    let short = try off("2026-11-18T01:00:00Z").handOver(at: now, in: S.calendar)
    #expect(short.paused?.until == S.date(18, 7, 20))
  }

  @Test func aLockTheyEndedStaysEnded() throws {
    let now = S.date(17, 23, 30)
    let hand = try S.app("v15").handOver(at: now, in: S.calendar, wasEnded: true)
    #expect(hand.paused == .init(from: now, until: nil))
  }

  // MARK: The next lock time

  /// Hours that run past noon, looked at after breakfast.
  @Test func aNightThatsOverDoesntStartAgain() throws {
    let app = try Self.only("22:30", "13:00")
    #expect(app.handOver(at: S.date(18, 8, 30), in: S.calendar).paused?.until == S.date(18, 13))
    #expect(app.handOver(at: S.date(18, 12, 30), in: S.calendar).paused?.until == S.date(18, 13))
    #expect(app.handOver(at: S.date(18, 13), in: S.calendar).paused == nil)
  }

  @Test func minutesChosenAfterMidnightCount() throws {
    let app = try Self.only("02:30", "10:00") {
      $0["gap"] = [
        "minutes": 30,
        "history": [
          ["night": "1970-01-01T00:00:00Z", "minutes": 15],
          ["night": "2026-11-18T00:00:00Z", "minutes": 30],
        ],
      ]
    }
    #expect(app.chosen.usual?.byWeekday[3]?.lock == TimeOfDay(2))
    #expect(app.handOver(at: S.date(18, 1), in: S.calendar).paused == nil)
  }

  // MARK: Hours

  /// Bed at 12:10 am after a Thursday was kept as Thursday until version 13, and as Friday from it on.
  @Test func aBedtimeAfterMidnightStaysOnItsOwnNight() throws {
    func app(_ version: String, _ days: [Int]) throws -> EarlierApp {
      try Self.only("00:10", "08:00", days: days, version: version) { $0["gap"] = ["minutes": 15] }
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

  /// An early version kept whatever number it found, so a high one says nothing about its shape.
  @Test func aNumberFromAnotherVersionIsntBelieved() throws {
    let app = try Self.only("00:10", "08:00", days: [4], version: "v12") {
      $0["schema"] = 15
      $0["minReader"] = nil
    }
    #expect(app.chosen.usual?.byWeekday.keys.sorted() == [5])
  }

  @Test func theNightsLockIsNeverLost() throws {
    let app = try S.changed("v15") { $0["pending"] = ["sleep": ["delete": [String: Any]()]] }
    #expect(app.isSetUp && app.chosen.apps.data == Data([1]) && app.chosen.usual != nil)
  }

  @Test func sleepInTheDayComesOver() throws {
    let app = try Self.only("08:00", "15:00", days: [2]) { $0["gap"] = ["minutes": 15] }
    // Tuesday morning belongs to Monday's evening.
    #expect(app.chosen.usual?.byWeekday.keys.sorted() == [2])
    let hand = app.handOver(at: S.date(17, 14), in: S.calendar)
    #expect(hand.paused?.until == S.date(17, 15))
    #expect(app.handOver(at: S.date(17, 7), in: S.calendar).paused == nil)
  }

  /// Minutes on both sides never make a lock longer than a day less 15 minutes.
  @Test func aLockIsNeverADayLong() throws {
    let app = try Self.only("12:00", "11:30") {
      $0["gap"] = ["minutes": 90]
      $0["after"] = ["minutes": 90]
    }
    #expect(
      app.chosen.usual?.byWeekday[3] == .init(lock: TimeOfDay(11, 45), unlock: TimeOfDay(11, 30)))
  }

  // MARK: Apps

  @Test func anAppTheDayKeepsOpenStaysOpen() throws {
    let app = try S.changed("v15") {
      var locks = $0["blocks"] as? [[String: Any]] ?? []
      locks[1]["apps"] = "AQ=="
      $0["blocks"] = locks
      $0["pending"] = nil
    }
    #expect(app.chosen.daytimeApps[S.study]?.keptOpen == Data([5]))
  }

  @Test func appsKeptOpenNeedACategoryAndANumber() throws {
    func kept(_ categories: Int, _ count: Int) throws -> Data? {
      try Self.only("22:30", "07:00") {
        var night = Self.night(Array(1...7), "22:30", "07:00")
        night["categoryCount"] = categories
        night["keptOpenCount"] = count
        night["keptOpen"] = "BQ=="
        $0["blocks"] = [night]
      }.chosen.apps.keptOpen
    }
    #expect(try kept(1, 1) == Data([5]))
    #expect(try kept(1, 0) == nil && kept(0, 1) == nil)
  }

  /// Its apps can't be read, so the earlier app locked none then. It mustn't lock the night's.
  @Test func aDaysLockWithoutAppsLocksNone() throws {
    let app = try S.changed("v15") {
      var locks = $0["blocks"] as? [[String: Any]] ?? []
      locks[1]["apps"] = NSNull()
      $0["blocks"] = locks
      $0["pending"] = nil
    }
    #expect(app.chosen.daytime.first?.on == false)
    #expect(app.chosen.daytimeApps[S.study]?.data == nil)
    #expect(app.chosen.daytimeApps[S.study] != nil)
  }

  // MARK: Odd files

  @Test func oneOddValueCostsOnlyItself() throws {
    let app = try S.changed("v15") {
      $0["supplies"] = "x"
      $0["blocks"] = ($0["blocks"] as? [Any] ?? []) + ["junk", ["id": "x"]]
      $0["gap"] = NSNull()
    }
    #expect(app.isSetUp && app.spent == nil)
    #expect(app.chosen.usual?.byWeekday[1]?.lock == TimeOfDay(23))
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
    #expect(app.isSetUp && app.chosen.usual != nil)
  }

  @Test func theSameNameAlwaysGivesTheSameId() {
    #expect(UUID(earlier: "home").uuidString == "6E9D6F7E-CC1B-2D40-5E14-72BFAFAF5BE4")
    let id = "0B5E1F7A-1111-4222-8333-444455556666"
    #expect(UUID(earlier: id).uuidString == id)
  }
}
