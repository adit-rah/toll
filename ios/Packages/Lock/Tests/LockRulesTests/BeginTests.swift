import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// Someone had the lock before this one.
struct BeginTests {
  static let old = ["w.2230-0700", "s.0701-0901", "t.1201-1216", "door", "hold", "sleep.1"]
  let study = UUID()

  /// The new version has just arrived, and the old lock's shield and timers are there.
  func updated(_ day: Int, _ hour: Int, _ minute: Int = 0, isShut: Bool) throws -> Lived {
    let lived = Lived()
    try lived.go(day, hour, minute)
    lived.phone.saved = .earlier
    lived.phone.oldShut = isShut
    for name in Self.old {
      let hours = LockTimer.Hours.daily(from: .init(3), to: .init(4))
      lived.phone.timers[name] = .init(timer: LockTimer(name: name, hours: hours), since: lived.now)
    }
    return lived
  }

  var start: LockStart {
    LockStart(
      usual: UsualHours(every: .init(lock: .init(22, 30), unlock: .init(7))),
      apps: AppChoice(data: Data([1]), count: 6))
  }

  @Test(arguments: [LockWake.timer("w.2230-0700", isStart: false), .tap, .place])
  func wokenBeforeTheAppIsOpenedItLetsGo(wake: LockWake) throws {
    let lived = try updated(8, 1, isShut: true)
    let mine = LockBook.retry(at: lived.now, in: lived.calendar)
    lived.phone.timers[mine.name] = .init(timer: mine, since: lived.now)
    lived.ask(nil, wake)
    #expect(!lived.isShut && lived.phone.timers.keys.sorted() == [mine.name])
    #expect(lived.phone.saved == .earlier)
  }

  /// Its own file may be gone too, or not readable yet. Only its timers are left to wake anyone.
  @Test(
    arguments: [FakePhone.Saved.nothing, .unreadable, .nowhere],
    [LockWake.timer("w.2230-0700", isStart: false), .tap, .app])
  func wokenWithNoFileItLetsGo(saved: FakePhone.Saved, wake: LockWake) throws {
    let lived = try updated(8, 1, isShut: true)
    lived.phone.saved = saved
    if wake != .timer("w.2230-0700", isStart: false) { lived.phone.timers = [:] }
    lived.ask(nil, wake)
    #expect(!lived.isShut && !lived.phone.oldShut)
    #expect(!lived.phone.timers.keys.contains { Self.old.contains($0) })
  }

  /// Otherwise the app would think the new lock was set up, and never bring anything over.
  @Test func wokenBeforeTheAppIsOpenedItWritesNoBook() throws {
    let lived = Lived(onIPhone: true)
    try lived.go(8, 1)
    let phone = try #require(lived.phone as? MadeUpIPhone)
    (phone.saved, phone.oldShut) = (.earlier, true)
    lived.ask(nil, .timer("w.2230-0700", isStart: false))
    #expect(!phone.oldShut)
    #expect(
      [LockFiles.book, LockFiles.spare, LockFiles.beside].allSatisfy { phone.files[$0] == nil })
    guard case .earlier = phone.read() else {
      Issue.record("it has to be the app's first time still")
      return
    }
  }

  /// A new phone, or one that lost the earlier lock's file. The app finds out which, and says so.
  @Test func withNothingThereTheAppBeginsIt() throws {
    let lived = Lived(onIPhone: true)
    try lived.go(8, 14)
    lived.ask(nil, .app)
    #expect(lived.phone.read().isFirst)
    // The times from a backup. The apps on it meant something on another phone only.
    lived.run.begin(
      with: LockStart(usual: start.usual, apps: AppChoice()), id: UUID(), at: lived.now)
    #expect(!lived.phone.read().isFirst && lived.status.state == .notSetUp(.apps))
    lived.use(to: try lived.date(12, 15))
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.use(to: try lived.date(12, 22, 30))
    #expect(lived.isShut && lived.broken() == nil)
    lived.use(to: try lived.date(13, 7))
    #expect(lived.book.nights.map(\.night) == [.dec(12)])
  }

  /// The app has to read what's there before it's taken down.
  @Test func anAppThatHasntReadTheOldLockLeavesIt() throws {
    let lived = try updated(8, 1, isShut: true)
    lived.ask(nil, .app)
    #expect(lived.phone.oldShut && lived.phone.timers.keys.sorted() == Self.old.sorted())
    lived.run.begin(with: start, id: UUID(), at: lived.now)
    #expect(!lived.phone.oldShut && !lived.isShut)
  }

  /// The first look was stopped before the old lock was gone, and now the disk is full.
  @Test func aFullDiskDoesntKeepTheOldLock() throws {
    let lived = try updated(8, 1, isShut: false)
    lived.run.begin(with: start, id: UUID(), at: lived.now)
    let left = LockTimer(name: "door", hours: .daily(from: .init(3), to: .init(4)))
    (lived.phone.oldShut, lived.phone.canWrite) = (true, false)
    lived.phone.timers["door"] = .init(timer: left, since: lived.now)
    lived.ask(nil, .tap)
    #expect(!lived.phone.oldShut)
  }

  /// A night that's going on is never joined, whatever the old lock was doing.
  @Test(arguments: [(7, 22, 31), (8, 1, 0), (8, 6, 59)])
  func openedInTheNightItStartsAtTheNextLock(day: Int, hour: Int, minute: Int) throws {
    let lived = try updated(day, hour, minute, isShut: true)
    lived.run.begin(with: start, id: UUID(), at: lived.now)
    #expect(!lived.isShut && !lived.phone.oldShut && !lived.status.isLocked)
    #expect(lived.broken() == nil)
    #expect(!lived.phone.timers.keys.contains { Self.old.contains($0) })
    lived.use(to: try lived.date(8, 22, 29))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 22, 30))
    #expect(lived.isShut && lived.broken() == nil)
    lived.use(to: try lived.date(9, 7))
    // The night it came in was the old lock's.
    #expect(!lived.isShut && lived.book.nights.map(\.night) == [.dec(8)])
  }

  @Test func openedInTheDayItStartsAtTheNextLock() throws {
    let lived = try updated(8, 15, isShut: false)
    lived.run.begin(with: start, id: UUID(), at: lived.now)
    #expect(!lived.isShut && !lived.phone.timers.keys.contains { Self.old.contains($0) })
    lived.use(to: try lived.date(8, 22, 29))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 22, 30))
    #expect(lived.isShut && lived.book.nights.isEmpty)
  }

  /// Their free time ran out, or the lock was off. An update never starts locking anyone's apps.
  @Test func whoeverWasntLockedArrivesPaused() throws {
    let lived = try updated(8, 1, isShut: false)
    var start = start
    start.isPaused = true
    lived.run.begin(with: start, id: UUID(), at: lived.now)
    #expect(!lived.isShut && lived.status.state == .paused(.chosen, until: nil))
    lived.use(to: try lived.date(8, 23, 30))
    #expect(!lived.isShut)
    lived.send(.resume)
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// The nights before this lock stay theirs, and none is there twice.
  @Test(arguments: [true, false]) func theNightsBeforeComeAlong(hasApps: Bool) throws {
    let lived = try updated(8, 10, isShut: false)
    let old = (0..<60).map { day in
      NightRecord(
        night: Night.dec(7).adding(-day, in: lived.calendar), planned: nil, start: .onTime,
        end: .onTime, version: 1)
    }
    var start = start
    start.nights = old
    if !hasApps { start.apps = AppChoice() }
    lived.run.begin(with: start, id: UUID(), at: lived.now)
    #expect(lived.book.nights.count == LockNumbers.nightsKept)
    #expect(lived.book.nights.last?.night == .dec(7))
    if !hasApps { lived.ask(.choose(AppChoice(data: Data([1]), count: 6))) }
    lived.use(to: try lived.date(8, 23))
    lived.use(to: try lived.date(9, 8))
    let nights = lived.book.nights.map(\.night)
    #expect(nights.suffix(2) == [.dec(7), .dec(8)] && Set(nights).count == nights.count)
  }

  /// They had turned the earlier lock off for some days.
  @Test func aPauseThatHasAnEndEnds() throws {
    let lived = try updated(8, 15, isShut: false)
    var start = start
    (start.isPaused, start.pausedUntil) = (true, try lived.date(10, 12))
    lived.run.begin(with: start, id: UUID(), at: lived.now)
    lived.use(to: try lived.date(9, 23, 30))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(10, 22, 30))
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// The fault of version 0.3.8: when the free nights ran out it stopped locking and didn't say so.
  @Test func itStillLocksAfterSixtyNightsWithNothingBought() throws {
    let lived = try updated(1, 15, isShut: false)
    lived.run.begin(with: start, id: UUID(), at: lived.now)
    let first = try lived.date(1, 22, 30)
    for night in 0..<60 {
      let lock = try #require(lived.calendar.date(byAdding: .day, value: night, to: first))
      lived.use(to: lock)
      #expect(lived.isShut && lived.status.isLocked, "night \(night)")
      lived.use(to: lock.addingTimeInterval(8.5 * 3600))
      #expect(!lived.isShut, "morning \(night)")
    }
  }

  @Test func stoppedHalfwayTheNextOpeningFinishes() throws {
    for steps in 0..<60 {
      let lived = try updated(8, 1, isShut: true)
      lived.phone.steps = steps
      lived.run.begin(with: start, id: UUID(), at: lived.now)
      let wasStopped = lived.phone.steps.map { $0 < 0 } ?? false
      lived.phone.steps = nil
      lived.run.begin(with: start, id: UUID(), at: lived.now)
      #expect(!lived.isShut && !lived.phone.oldShut && lived.broken() == nil, "\(steps) steps")
      #expect(!lived.phone.timers.keys.contains { Self.old.contains($0) }, "\(steps) steps")
      if !wasStopped { return }
    }
    Issue.record("it never finished")
  }

  @Test func theRestComesAcross() throws {
    let lived = try updated(8, 9, 30, isShut: false)
    var start = start
    let games = AppChoice(data: Data([2]), count: 2)
    start.daytime = [
      DaytimeLock(
        id: study, name: "Study", weekdays: Set(1...7), from: .init(9), to: .init(12))
    ]
    start.daytimeApps = [study: games]
    start.counted = [lived.now, lived.now]
    lived.run.begin(with: start, id: UUID(), at: lived.now)
    #expect(!lived.isShut && lived.status.unlocksLeft == 1)
    #expect(lived.book.ownApps(of: study) == games)
    lived.use(to: try lived.date(9, 10))
    #expect(!lived.isShut && lived.book.daytime.map(\.on) == [false])
    var on = start.daytime[0]
    on.on = true
    lived.send(.saveDaytime(on))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(10, 10))
    #expect(lived.isShut && lived.broken() == nil)
  }
}
