import Foundation
import Promises
import SavedFiles
import Testing

@testable import EarlierFiles
@testable import Start

@Suite struct LockSeedTests {
  let night = TimeOfDay(23)
  let chosen = Data([1])

  private func handOver(count: Int?, paused: HandOver.Paused? = nil) -> HandOver {
    let apps = EarlierApp.Apps(data: chosen, count: count, keptOpen: Data([2]))
    let daytimeApps = [UUID(): EarlierApp.Apps(data: chosen, count: nil, keptOpen: nil)]
    return HandOver(
      chosen: .init(
        usual: UsualHours(every: UsualHours.Hours(lock: night, unlock: TimeOfDay(7))),
        rules: NightRules(unlocksAWeek: 3), apps: apps,
        daytime: [
          DaytimeLock(
            id: UUID(), name: "Study", weekdays: [2], from: TimeOfDay(9), to: TimeOfDay(17),
            on: false)
        ], daytimeApps: daytimeApps),
      counted: [Date(timeIntervalSince1970: 100)], paused: paused)
  }

  @Test func whatWasSetUpComesOverWhole() throws {
    let old = handOver(count: 4)
    let seed = LockSeed(.earlier(old), nights: []) { _ in 9 }
    #expect(seed.usual == old.chosen.usual)
    #expect(seed.rules == old.chosen.rules)
    #expect(seed.apps == AppChoice(data: chosen, count: 4, keptOpen: Data([2])))
    #expect(seed.daytime == old.chosen.daytime)
    #expect(seed.daytimeApps.values.map(\.count) == [9])
    #expect(seed.counted == old.counted)
    #expect(!seed.isPaused)
  }

  /// The earlier file didn't always say how many apps there were.
  @Test func iPhoneCountsWhatTheFileDidNot() {
    #expect(LockSeed(.earlier(handOver(count: nil)), nights: []) { _ in 7 }.apps.count == 7)
    #expect(LockSeed(.earlier(handOver(count: nil)), nights: []) { _ in nil }.apps.count == 0)
  }

  @Test(arguments: [Date(timeIntervalSince1970: 500), nil])
  func aLockThatHadStoppedStaysStopped(_ until: Date?) {
    let paused = HandOver.Paused(from: Date(timeIntervalSince1970: 100), until: until)
    let seed = LockSeed(.earlier(handOver(count: 1, paused: paused)), nights: []) { _ in 1 }
    #expect(seed.isPaused)
    #expect(seed.pausedUntil == until)
  }

  @Test func aBackupBringsTimesAndNoApps() {
    let copy = SettingsCopy(
      usual: UsualHours(every: UsualHours.Hours(lock: night, unlock: TimeOfDay(7))),
      rules: NightRules(unlocksAWeek: 2), daytime: [], phone: "other")
    let seed = LockSeed(.backup(copy), nights: []) { _ in 3 }
    #expect(seed.usual == copy.usual)
    #expect(seed.rules == copy.rules)
    #expect(seed.apps == AppChoice())
    #expect(!seed.isPaused)
  }

  @Test func someoneNewHasNothingButTheNights() {
    let nights = [NightRecord]()
    let seed = LockSeed(.nothing, nights: nights) { _ in 3 }
    #expect(seed.usual == nil)
    #expect(seed.apps == AppChoice())
    #expect(seed.daytime.isEmpty)
  }
}
