import Foundation
import Promises
import Testing

@testable import EarlierFiles

/// Every sample of the earlier app's file comes over as the person it held.
struct UpgradeTests {
  typealias S = Samples

  @Test func everySampleIsTried() throws {
    let folder = try #require(Bundle.module.resourceURL).appending(path: "Samples")
    let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
      .filter { $0.hasSuffix(".json") }.map { String($0.dropLast(5)) }
    #expect(Set(names) == Set(S.all))
    #expect(S.all.count == 26)
  }

  /// While the earlier app is still here, a new shape of its file needs a sample here too.
  @Test func theSamplesAreTheEarlierAppsOwn() throws {
    let packages = URL(filePath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let theirs = packages.appending(path: "TollCore/Tests/TollCoreTests/Fixtures/state")
    guard let names = try? FileManager.default.contentsOfDirectory(atPath: theirs.path) else {
      return
    }
    for name in names where name.hasSuffix(".json") {
      let ours = try S.data(String(name.dropLast(5)))
      #expect(try ours == Data(contentsOf: theirs.appending(path: name)), "\(name)")
    }
  }

  @Test(arguments: Samples.all) func appsTimesAndPlacesComeOver(_ name: String) throws {
    let app = try S.app(name)
    let version = S.version(name)
    #expect(app.isSetUp && !app.isNewer)
    #expect(app.schema == (version < 2 ? 1 : version < 3 ? 2 : Int(version)))
    let before = version < 2.08 ? 0 : 15
    let after = version < 4 ? 0 : 10
    let hours = UsualHours.Hours(lock: TimeOfDay(22, 30 - before), unlock: TimeOfDay(7, after))
    #expect(app.chosen.usual == UsualHours(every: hours))
    #expect(app.chosen.apps.data == Data([1]))
    #expect(app.chosen.apps.count == (version < 2 ? nil : 4))
    #expect(app.chosen.apps.keptOpen == nil)
    #expect(app.chosen.rules == NightRules(unlocksAWeek: version < 9 ? 3 : 4, onlyAtHome: true))
    let home = try #require(app.chosen.places.first)
    #expect(home.id == S.home && home.isHome)
    #expect(home.latitude == 51.5 && home.longitude == -0.12 && home.meters == 150)
    #expect(app.seen.contains { $0.place == S.home && $0.isInside })
    #expect(app.wantsReminder == (version >= 7))
    guard version >= 2 else { return }
    #expect(app.chosen.places.map(\.id) == [S.home, S.library])
    // It locked other apps, and there's one list of apps now.
    #expect(
      app.chosen.daytime == [
        DaytimeLock(
          id: S.study, name: "Study", weekdays: [2, 3, 4, 5, 6], from: TimeOfDay(9),
          to: TimeOfDay(17), place: S.library)
      ])
    #expect(app.chosen.daytimeApps[S.study]?.data != nil)
  }

  @Test(arguments: Samples.all) func aLockThatsOnEndsWhenItWasGoingTo(_ name: String) throws {
    let app = try S.app(name)
    let version = S.version(name)
    let now = S.date(17, 23, 30)
    let hand = app.handOver(at: now, in: S.calendar)
    let on = try #require(hand.night)
    #expect(on.night == Night(year: 2026, month: 11, day: 17))
    #expect(on.span.unlock == S.date(18, 7))
    // From version 5 this week locked 30 minutes earlier still.
    let minutes = version < 2.08 ? 30 : version < 5 ? 15 : -15
    #expect(on.span.lock == S.date(17, 22) + Double(minutes * 60))
    #expect(hand.tonight == nil && hand.daytimeOn.isEmpty && hand.paused == nil)
    // What was waiting still waits.
    #expect((hand.later != nil) == (version >= 2))
    #expect(hand.chosen == app.chosen)
    #expect(hand.counted.count == (version < 9 ? 0 : 1))
    #expect(hand.opened == nil)
  }

  @Test func theNightsOwnEditStartsOnceNothingIsLocked() throws {
    let app = try S.app("v2-10-last-night")
    let morning = app.handOver(at: S.date(18, 8), in: S.calendar)
    #expect(morning.night == nil && morning.later == nil)
    #expect(
      morning.chosen.usual?.byWeekday[4] == .init(lock: TimeOfDay(22, 45), unlock: TimeOfDay(7)))
    #expect(morning.chosen.daytime.isEmpty)
    #expect(morning.tonight == nil)
  }

  @Test func tonightKeepsThisWeeksEarlierStart() throws {
    let app = try S.changed("v15") { $0["pending"] = [String: Any]() }
    let hand = app.handOver(at: S.date(18, 15), in: S.calendar)
    // 30 minutes before sleep from now on, and 30 more this week.
    #expect(hand.chosen.usual?.byWeekday[4]?.lock == TimeOfDay(22))
    #expect(hand.tonight?.span == Span(lock: S.date(18, 21, 30), unlock: S.date(19, 7, 20)))
    let next = app.handOver(at: S.date(24, 15), in: S.calendar)
    #expect(next.tonight == nil)
  }

  @Test func anUnlockUnderWayStillEnds() throws {
    let now = S.date(17, 23, 5)
    for name in ["v9", "v15"] {
      let hand = try S.app(name).handOver(at: now, in: S.calendar)
      #expect(hand.opened == .init(from: S.date(17, 23, 1), until: S.date(17, 23, 11)))
      #expect(hand.night?.span.unlock == S.date(18, 7))
    }
  }

  @Test func unlocksUsedThisWeekStayUsed() throws {
    let app = try S.app("v15")
    #expect(app.handOver(at: S.date(22, 15), in: S.calendar).counted == [S.date(22, 15)])
    // Monday before noon is still last week, and after it a new one.
    #expect(app.handOver(at: S.date(23, 11), in: S.calendar).counted.count == 1)
    #expect(app.handOver(at: S.date(23, 12), in: S.calendar).counted.isEmpty)
  }
}
