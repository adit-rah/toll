import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// The lock's code for iPhone, on a made-up one: what it writes, what it asks of Apple's calls, and
/// what it does with an odd answer.
struct IPhoneTests {
  let mine = LockFiles.book

  func phone(of lived: Lived) throws -> MadeUpIPhone { try #require(lived.phone as? MadeUpIPhone) }

  func setUp() throws -> (Lived, MadeUpIPhone) {
    let lived = Lived(onIPhone: true)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    return (lived, try phone(of: lived))
  }

  /// Both files are gone in the daytime. iPhone still has the timers, so it isn't a new phone.
  @Test func aLockThatIsGoneIsntANewPhone() throws {
    let (lived, phone) = try setUp()
    #expect(phone.timers.keys.allSatisfy(LockBook.isTimer))
    phone.files = [:]
    #expect(!phone.read().isFirst && lived.status.state != .notSetUp(.times))
    lived.ask(nil, .app)
    #expect(lived.book.needsApps && lived.book.faults.contains { $0.kind == .fileLost })
  }

  // MARK: Timers

  /// Coming back to the app looks at the lock, and a phone test may be waiting for its own timer.
  @Test func thePhoneTestsTimerIsLeft() throws {
    let (lived, phone) = try setUp()
    let probe = LockTimer(name: "phonetest.probe", hours: .daily(from: .init(14), to: .init(15)))
    let stray = LockTimer(name: "nobodys", hours: .daily(from: .init(14), to: .init(15)))
    phone.timers[probe.name] = .init(timer: probe, since: lived.now)
    phone.timers[stray.name] = .init(timer: stray, since: lived.now)
    lived.ask(nil, .app)
    #expect(phone.timers[probe.name] != nil && phone.timers[stray.name] == nil)
  }

  @Test func aTimerIsTheTimeOnTheWall() throws {
    let lived = Lived()
    let night = LockTimer(
      name: "night", hours: .daily(from: .init(23, 10), to: .init(7)), secondLook: 10)
    let daily = TimerHours(night, in: lived.calendar)
    #expect(daily.start == DateComponents(hour: 23, minute: 10))
    #expect(daily.end == DateComponents(hour: 7, minute: 0))
    #expect(daily.repeats && daily.warning == 460)
    let span = Span(lock: try lived.date(7, 23, 10, second: 9), unlock: try lived.date(8, 7))
    let once = TimerHours(LockTimer(name: "end", hours: .once(span)), in: lived.calendar)
    #expect(
      once.start
        == DateComponents(year: 2026, month: 12, day: 7, hour: 23, minute: 10, second: 9))
    #expect(!once.repeats && once.warning == nil)
    var buddhist = Calendar(identifier: .buddhist)
    buddhist.timeZone = lived.calendar.timeZone
    #expect(
      TimerHours(LockTimer(name: "end", hours: .once(span)), in: buddhist).start.year == 2026)
  }

  /// It was just woken by one of them, so "there are none" isn't an answer.
  @Test func anEmptyListOfTimersStartsNothing() throws {
    let (lived, phone) = try setUp()
    let before = phone.timers.mapValues(\.since)
    phone.hidesTimers = true
    lived.now += 3600
    lived.ask(nil, .timer("midday", isStart: false))
    #expect(phone.timers.mapValues(\.since) == before)
    #expect(lived.book.faults.isEmpty)
  }

  // MARK: Access

  @Test func anExtensionIsOnlyRunWithAccess() throws {
    let (lived, phone) = try setUp()
    try lived.go(7, 23, 10)
    phone.access = .notAsked
    phone.isExtension = true
    #expect(phone.reading(for: lived.book).access == .allowed)
    phone.isExtension = false
    #expect(phone.reading(for: lived.book).access == .notAsked)
    lived.ask(nil)
    #expect(!lived.isShut && !lived.status.isLocked)
  }

  /// iPhone forgets what the choices stood for, and doesn't say so. Nothing may be called locked then.
  @Test func appsAreChosenAgainAfterAccessWasGone() throws {
    let (lived, phone) = try setUp()
    phone.access = .off
    lived.ask(nil)
    #expect(lived.status.state == .broken(.accessOff))
    phone.access = .allowed
    lived.ask(nil)
    #expect(lived.status.state == .broken(.appsGone))
    try lived.go(7, 23, 10)
    lived.hear()
    #expect(!lived.isShut && !lived.status.isLocked)
    lived.ask(.choose(AppChoice(data: Data([4]), count: 2)))
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// An extension's word for it isn't enough to throw the choices away.
  @Test func anExtensionNeverVoidsTheChoices() throws {
    let (lived, phone) = try setUp()
    phone.isExtension = true
    phone.access = .off
    lived.ask(nil, .timer("midday", isStart: true))
    phone.access = .allowed
    try lived.go(7, 23, 10)
    lived.hear()
    #expect(lived.isShut)
  }

  // MARK: Shields

  /// iPhone can't list the shields there are, so "Delete everything" opens these by name.
  @Test func noShieldHasANameThatDeletingDoesntKnow() throws {
    let known = Set(["lock"] + (1...20).map { "lock.\($0)" })
    let (lived, phone) = try setUp()
    try lived.go(7, 9)
    for number in 0..<30 {
      let id = UUID()
      lived.send(
        .saveDaytime(
          DaytimeLock(
            id: id, name: "", weekdays: Set(1...7), from: .init(10), to: .init(11))))
      lived.ask(.choose(AppChoice(data: Data([9, UInt8(number)]), count: 1), for: id))
    }
    lived.use(to: try lived.date(7, 10))
    #expect(phone.shields.count > 15 && known.isSuperset(of: phone.shields.keys))
    lived.use(to: try lived.date(7, 11))
    #expect(phone.shields.isEmpty)
  }

  @Test func eachListOfAppsHasItsOwnShield() throws {
    let (lived, phone) = try setUp()
    let study = UUID()
    let games = AppChoice(data: Data([2]), count: 1)
    lived.send(
      .saveDaytime(
        DaytimeLock(
          id: study, name: "Study", weekdays: Set(1...7), from: .init(22), to: .init(23, 30))))
    lived.ask(.choose(games, for: study))
    lived.use(to: try lived.date(7, 22))
    #expect(phone.shields == ["lock": games])
    lived.use(to: try lived.date(7, 23, 10))
    #expect(phone.shields == ["lock": lived.book.nightChoice, "lock.1": games])
    lived.use(to: try lived.date(7, 23, 30))
    #expect(phone.shields == ["lock": lived.book.nightChoice])
    lived.use(to: try lived.date(8, 7))
    #expect(phone.shields.isEmpty)
  }

  // MARK: Files

  @Test func whatCantBeReadIsKept() throws {
    let (lived, phone) = try setUp()
    for broken in ["one", "two", "three", "four", "four"] {
      phone.files[mine] = Data(broken.utf8)
      lived.ask(nil)
      lived.ask(nil)
    }
    let kept = phone.files.filter { $0.key.contains("aside") }
      .map { String(decoding: $0.value, as: UTF8.self) }
    #expect(kept.sorted() == ["four", "one", "two"])
    #expect(lived.book.faults.contains { $0.kind == .fileLost })
  }

  /// A part of it can't be read, and the next write would lose it for good.
  @Test func aFileWithABadPartIsKeptToo() throws {
    let (lived, phone) = try setUp()
    try lived.edit { $0["rules"] = "?" }
    let file = phone.files[mine]
    lived.ask(nil)
    #expect(phone.files["lock.aside-1.json"] == file && phone.files[mine] != file)
  }

  @Test func whatCantBeKeptIsntWrittenOver() throws {
    let (lived, phone) = try setUp()
    phone.files[mine] = Data("?".utf8)
    phone.canWrite = false
    lived.ask(nil)
    #expect(phone.files[mine] == Data("?".utf8))
  }

  /// Access went while nobody looked, whatever the files are like. That's what the person has to mend.
  @Test(arguments: [FakePhone.Saved.book, .newer, .unreadable, .nowhere])
  func withoutAccessNoFileIsBlamed(saved: FakePhone.Saved) throws {
    let (lived, phone) = try setUp()
    lived.use(to: try lived.date(8, 1))
    phone.saved = saved
    phone.access = .off
    #expect(lived.status.state == .broken(.accessOff))
    lived.ask(nil)
    #expect(lived.status.state == .broken(.accessOff) && !lived.isShut)
  }

  @Test func withoutTheSharedFolderNothingChanges() throws {
    let (lived, phone) = try setUp()
    lived.use(to: try lived.date(8, 1))
    let (files, timers) = (phone.files, phone.timers.keys)
    phone.saved = .nowhere
    lived.ask(nil, .timer("night.2310-0700", isStart: false))
    lived.ask(nil)
    #expect(lived.isShut && phone.files == files && phone.timers.keys == timers)
  }

  /// Every file is gone, and what's left is a timer that only ever starts after an unlock time.
  @Test func aLostLockEndsAtTheUsualTime() throws {
    let (lived, phone) = try setUp()
    lived.use(to: try lived.date(8, 1))
    phone.files = [:]
    lived.ask(nil)
    #expect(lived.isShut && lived.status.isLocked && lived.broken() == nil)
    lived.use(to: try lived.date(8, 7, 1))
    #expect(!lived.isShut)
  }

  /// The same, and nothing is set that would open them.
  @Test func aLostLockThatNothingWouldEndOpens() throws {
    let (lived, phone) = try setUp()
    lived.use(to: try lived.date(8, 1))
    phone.files = [:]
    phone.timers = [:]
    lived.ask(nil, .timer("midday", isStart: false))
    #expect(!lived.isShut && lived.status.state == .broken(.appsGone) && lived.book.needsApps)
  }

  /// Back from a newer version: what this one kept beside its file is from long ago.
  @Test func anOldFileBesideANewerOneIsntUsed() throws {
    let (lived, phone) = try setUp()
    phone.saved = .newer
    lived.send(.skipTonight)
    #expect(phone.files[LockFiles.beside] != nil && lived.book.tonight != nil)
    phone.saved = .book
    lived.use(to: try lived.date(9, 12))
    phone.saved = .newer
    lived.use(to: try lived.date(9, 23, 10))
    #expect(lived.isShut && lived.book.nights.last?.night == .dec(8))
  }

  /// The app was stopped anywhere in the first look after an update, and isn't opened again.
  @Test func aFirstLookCutOffLocksNobodyForGood() throws {
    for steps in 0..<60 {
      let lived = Lived(onIPhone: true)
      try lived.go(8, 1)
      let phone = try phone(of: lived)
      phone.saved = .earlier
      phone.oldShut = true
      let start = LockStart(
        usual: UsualHours(every: .init(lock: .init(22, 30), unlock: .init(7))),
        apps: AppChoice(data: Data([1]), count: 6))
      phone.steps = steps
      lived.run.begin(with: start, id: UUID(), at: lived.now)
      let wasStopped = phone.steps.map { $0 < 0 } ?? false
      phone.steps = nil
      lived.use(to: try lived.date(8, 7))
      #expect(phone.shield == .open, "\(steps) steps")
      if !wasStopped { return }
    }
    Issue.record("it never finished")
  }
}
