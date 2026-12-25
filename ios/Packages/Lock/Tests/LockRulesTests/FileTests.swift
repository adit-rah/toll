import Foundation
import Promises
import Testing

@testable import LockRules

/// The lock's file is gone, broken, or a newer version's. Nothing here may unlock by accident.
struct FileTests {
  func locked() throws -> Lived {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(8, 1))
    return lived
  }

  @Test func withNoFilesNothingChanges() throws {
    for saved in [FakePhone.Saved.nowhere, .unreadable, .nothing] {
      let lived = try locked()
      lived.phone.saved = saved
      let timers = Array(lived.phone.timers.keys)
      for wake in [LockWake.tap, .place, .timer("midday", isStart: true)] {
        lived.ask(nil, wake)
        #expect(lived.isShut && lived.phone.saved == saved)
        // Of its own it only adds the one that looks again, and the one that opens apps in the end.
        let new = Set(lived.phone.timers.keys).subtracting(timers)
        #expect(new.allSatisfy { $0.hasPrefix("retry.") || $0.hasPrefix("end.8.7.0.0-") })
        #expect(timers.allSatisfy(lived.phone.timers.keys.contains))
      }
    }
  }

  @Test func anUnreadableFileCanOnlyUnlockWhenItIsOver() throws {
    let lived = try locked()
    lived.phone.saved = .unreadable
    let file = lived.phone.data
    try lived.go(8, 6, 59)
    lived.ask(nil, .tap)
    #expect(lived.isShut)
    try lived.go(8, 7)
    lived.ask(nil, .tap)
    #expect(!lived.isShut && lived.phone.data == file)
  }

  /// The phone restarted in the evening and the night began before anyone unlocked it.
  @Test func aStartThatCouldntReadIsTriedAgain() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(7, 22))
    lived.phone.saved = .unreadable
    lived.use(to: try lived.date(7, 23, 25))
    #expect(!lived.isShut)
    lived.phone.saved = .book
    lived.use(to: lived.now + 300)
    #expect(lived.isShut && lived.broken() == nil)
    #expect(!lived.phone.timers.keys.contains { $0.hasPrefix("retry") })
  }

  @Test func theMorningCheckUnlocksWithNothingToRead() throws {
    let lived = try locked()
    lived.phone.saved = .unreadable
    lived.phone.spare = nil
    try lived.go(8, 7, 1)
    lived.ask(nil, .timer("night.2310-0700", isStart: false))
    #expect(lived.isShut)
    lived.ask(nil, .timer("check.0701-1201", isStart: true))
    #expect(!lived.isShut)
  }

  @Test func aLostFileDuringALockIsToldAndCanBeOpened() throws {
    let lived = try locked()
    lived.phone.saved = .nothing
    lived.phone.hadOne = true
    lived.ask(nil)
    // Apps are shut, so that's what it says, and it asks for them to be chosen again.
    #expect(lived.isShut && lived.status.isLocked && lived.book.needsApps)
    #expect(lived.send(.unlock(.urgent))?.refusal == nil)
    #expect(!lived.isShut)
    lived.ask(.choose(AppChoice(data: Data([1]), count: 3)))
    #expect(lived.book.faults.contains { $0.kind == .fileLost } && !lived.book.needsApps)
    lived.use(to: try lived.date(8, 7))
    #expect(!lived.isShut && lived.status.state == .notSetUp(.times))
  }

  @Test func aNewerFileIsReadAndNeverWritten() throws {
    let lived = try Lived.setUp()
    lived.phone.saved = .newer
    let file = lived.phone.data
    lived.use(to: try lived.date(8, 1))
    #expect(lived.isShut)
    #expect(lived.send(.setUsual(UsualHours(byWeekday: [:])))?.refusal == .readOnly)
    #expect(lived.ask(.choose(AppChoice()))?.refusal == .readOnly)
    #expect(lived.send(.unlock(.urgent))?.refusal == nil)
    #expect(!lived.isShut)
    lived.use(to: lived.now + 300)
    #expect(lived.isShut)
    lived.use(to: try lived.date(8, 7))
    #expect(!lived.isShut && lived.phone.data == file)
    // The nights and the timers are kept beside it.
    #expect(lived.book.nights.last?.start == .onTime && lived.book.nights.last?.urgent == 1)
    lived.phone.timers = [:]
    lived.ask(nil)
    #expect(lived.phone.timers.keys.contains("night.2310-0700"))
    #expect(lived.send(.skipTonight)?.refusal == nil)
    lived.use(to: try lived.date(9, 1))
    #expect(!lived.isShut)
  }

  /// One part of the file can't be read. The rest still locks, and someone is told.
  @Test func oneBadPartDoesntLoseTheRest() throws {
    let lived = try Lived.setUp()
    lived.send(.savePlace(SavedPlace(id: UUID(), name: "", latitude: 0, longitude: 0, meters: 9)))
    try lived.edit { all in
      for key in ["rules", "places", "timers", "note", "pause"] { all[key] = "?" }
    }
    lived.use(to: try lived.date(7, 23, 10))
    #expect(lived.isShut)
    let fault = try #require(lived.book.faults.first { $0.kind == .fileLost })
    #expect(fault.detail == "rules,places,pause,note,timers")
  }

  @Test func whatCantBeSavedIsRefused() throws {
    let lived = try Lived.setUp()
    lived.phone.canWrite = false
    #expect(lived.send(.skipTonight)?.refusal == .readOnly)
    try lived.go(7, 22)
    #expect(lived.send(.lockNow(from: .app))?.refusal == .readOnly)
    #expect(!lived.isShut)
    // Nothing locks that isn't written down.
    lived.use(to: try lived.date(8, 1))
    #expect(!lived.isShut && lived.broken() == nil)
    lived.phone.canWrite = true
    lived.ask(nil)
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// The night is written down, and the daytime lock beside it can't be: neither its start nor its end
  /// touches the night's apps.
  @Test(arguments: [LockWake.app, .timer("day.0100-0200", isStart: false)], [true, false])
  func aFullDiskKeepsTheNightWhenAnotherLockChanges(wake: LockWake, wasOn: Bool) throws {
    let lived = try Lived.setUp()
    let study = UUID()
    let games = AppChoice(data: Data([7]), count: 1)
    lived.send(
      .saveDaytime(
        DaytimeLock(id: study, name: "", weekdays: Set(1...7), from: .init(1), to: .init(2))))
    lived.ask(.choose(games, for: study))
    lived.use(to: try lived.date(8, wasOn ? 1 : 0, 30))
    let night = lived.book.nightChoice
    #expect(lived.phone.shut == (wasOn ? [night, games] : [night]))
    lived.phone.canWrite = false
    lived.now = try lived.date(8, wasOn ? 2 : 1, 1)
    lived.ask(nil, wake)
    #expect(lived.phone.shut == [night] && lived.status.isLocked)
    lived.use(to: try lived.date(8, 6, 59))
    #expect(lived.phone.shut == [night])
    lived.use(to: try lived.date(8, 7))
    #expect(!lived.isShut)
  }

  @Test func anotherPhoneForgetsTheLock() throws {
    let lived = try locked()
    lived.phone.id = "a new phone"
    lived.phone.shield = .open
    lived.phone.timers = [:]
    lived.ask(nil)
    #expect(!lived.isShut && lived.status.state == .notSetUp(.apps))
    #expect(lived.book.usual != nil)
  }
}

/// The file is read by a program that may use 6 MB in all.
struct SizeTests {
  @Test func aFullFileStaysSmall() throws {
    let lived = try Lived.setUp()
    for hour in 9...11 {
      lived.send(
        .saveDaytime(
          DaytimeLock(
            id: UUID(), name: "A long name for a lock", weekdays: Set(1...7), from: .init(hour),
            to: .init(hour, 40))))
    }
    for day in 8..<78 {
      let night = try lived.date(7, 23, 10) + Double(day - 8) * 86_400
      lived.skip(to: night)
      lived.hear()
      for _ in 0..<5 {
        lived.send(.unlock(.urgent))
        lived.now += 600
        lived.hear()
      }
      lived.phone.refuses = { _ in day % 2 == 0 }
      lived.phone.timers = [:]
      lived.ask(nil)
    }
    #expect(lived.book.nights.count == 40 && lived.book.faults.count == 60)
    let size = try #require(lived.phone.data).count
    #expect(size < 40_000, "\(size) bytes")
  }
}
