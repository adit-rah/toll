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

  @Test(arguments: Samples.all) func appsAndTimesComeOver(_ name: String) throws {
    let app = try S.app(name)
    #expect(app.isSetUp)
    #expect(app.chosen.apps.data == Data([1]))
    #expect(app.chosen.apps.count == (S.version(name) < 2 ? nil : 4))
    #expect(app.chosen.apps.keptOpen == nil)
    #expect(app.chosen.usual == UsualHours(every: S.hours(name)))
    // Home comes over with it, for whoever had their apps lock only there.
    #expect(app.chosen.rules == NightRules(unlocksAWeek: 3, onlyAtHome: !app.chosen.places.isEmpty))
    #expect(app.chosen.places.allSatisfy { $0.isHome })
  }

  /// The update came in the night. Nothing locks until the next lock time, and nothing stays.
  @Test(arguments: Samples.all) func theNextLockIsTheNextLockTime(_ name: String) throws {
    let app = try S.app(name)
    let end = S.date(18, 0) + Double(S.hours(name).unlock.minutes * 60)
    let night = app.handOver(at: S.date(17, 23, 30), in: S.calendar)
    #expect(night.paused == .init(from: S.date(17, 23, 30), until: end))
    #expect(night.counted.count == (S.version(name) < 9 ? 0 : 1))
    #expect(app.handOver(at: end, in: S.calendar).paused == nil)
    #expect(app.handOver(at: S.date(18, 15), in: S.calendar).paused == nil)
  }

  @Test(arguments: ["v1", "v2-04-only-at-place", "v15"])
  func onlyAtHomeComesOverOn(_ name: String) throws {
    let app = try S.app(name)
    #expect(app.chosen.rules.onlyAtHome)
    #expect(app.chosen.places.map(\.latitude) == [51.5])
    #expect(app.chosen.places.map(\.meters) == [150])
  }

  @Test func someoneWhoLockedEverywhereStillDoes() throws {
    let app = try S.changed("v15") { $0["location"] = "scheduleOnly" }
    #expect(!app.chosen.rules.onlyAtHome)
    #expect(app.chosen.places.isEmpty)
  }

  @Test func daytimeLocksComeOverTurnedOff() throws {
    let app = try S.changed("v15") { $0["pending"] = nil }
    #expect(
      app.chosen.daytime == [
        DaytimeLock(
          id: S.study, name: "Study", weekdays: [2, 3, 4, 5, 6], from: TimeOfDay(9),
          to: TimeOfDay(17), on: false)
      ])
    #expect(app.chosen.daytimeApps[S.study]?.data == Data([2]))
    #expect(app.chosen.daytimeApps[S.study]?.keptOpen == Data([5]))
    #expect(app.chosen.rules.unlocksAWeek == 4)
    // One deleted while it was locked is gone.
    #expect(try S.app("v15").chosen.daytime.isEmpty)
  }

  @Test func unlocksUsedThisWeekStayUsed() throws {
    let app = try S.app("v15")
    #expect(app.handOver(at: S.date(22, 15), in: S.calendar).counted == [S.date(22, 15)])
    // Monday before noon is still last week, and after it a new one.
    #expect(app.handOver(at: S.date(23, 11), in: S.calendar).counted.count == 1)
    #expect(app.handOver(at: S.date(23, 12), in: S.calendar).counted.isEmpty)
  }

  @Test func anotherIPhoneAsksForTheAppsAndKeepsTheRest() throws {
    let app = try S.changed("v15") { $0["pending"] = nil }
    let there = app.forgettingApps()
    #expect(there.chosen.apps.data == nil && there.chosen.daytimeApps[S.study]?.data == nil)
    #expect(there.chosen.daytimeApps.count == 1)
    #expect(there.chosen.usual == app.chosen.usual && there.chosen.daytime == app.chosen.daytime)
    let now = S.date(18, 15)
    #expect(
      there.handOver(at: now, in: S.calendar).counted
        == app.handOver(at: now, in: S.calendar).counted)
  }
}
