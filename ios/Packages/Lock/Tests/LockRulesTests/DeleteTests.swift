import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// Someone deletes everything, and other programs are still at work.
struct DeleteTests {
  func locked() throws -> (Lived, MadeUpIPhone) {
    let lived = Lived(onIPhone: true)
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    lived.use(to: try lived.date(8, 2))
    #expect(lived.isShut)
    return (lived, try #require(lived.phone as? MadeUpIPhone))
  }

  /// Whatever its files look like.
  @Test(arguments: [FakePhone.Saved.book, .newer, .unreadable, .earlier, .nothing])
  func nothingIsLeft(saved: FakePhone.Saved) throws {
    let (lived, phone) = try locked()
    lived.send(.skipTonight)
    phone.files["lock.aside-2.json"] = Data([1])
    phone.files[LockFiles.beside] = Data([1])
    phone.saved = saved
    #expect(lived.send(.deleteEverything)?.refusal == nil)
    #expect(phone.files.isEmpty && phone.timers.isEmpty && phone.shields.isEmpty)
    #expect(lived.status.state == .notSetUp(.apps))
  }

  static let late: [LockCommand] = [
    .choose(AppChoice(data: Data([1]), count: 6)), .lockNow(from: .widget), .undo(from: .widget),
    .setUsual(UsualHours(every: .init(lock: .init(23), unlock: .init(7)))), .lockAgain,
    .unlock(.fiveMinutes), .unlock(.urgent), .unlockForHelp, .imUp, .resume, .deleteEverything,
  ]
  static let wakes: [LockWake] = [
    .app, .tap, .place, .timer("night.2310-0700", isStart: true),
    .timer("relock.12345678.8.2.10.0-8.7.0.0.-300", isStart: true),
  ]

  /// It was on its way, and its turn comes after everything is gone.
  @Test(arguments: late, wakes)
  func aLateCommandWritesNothing(command: LockCommand, wake: LockWake) throws {
    let (lived, phone) = try locked()
    lived.send(.deleteEverything)
    let answer = lived.ask(command, wake)
    // Reaching for help is never refused, also when there's nothing to open.
    let isRefused = ![.deleteEverything, .unlockForHelp].contains(command)
    #expect((answer?.refusal != nil) == isRefused)
    lived.ask(nil, wake)
    #expect(phone.files.isEmpty && phone.timers.isEmpty && !lived.isShut)
    #expect(phone.read().isFirst)
    lived.use(to: try lived.date(10, 1))
    #expect(phone.files.isEmpty && !lived.isShut)
  }

  /// iPhone held on to the shield, so something was here. The way out opens it, and nothing it writes
  /// down can lock.
  @Test(arguments: [LockCommand.unlock(.urgent), .unlockForHelp, .imUp])
  func aWayOutOpensWithNothingThere(command: LockCommand) throws {
    let (lived, phone) = try locked()
    lived.send(.deleteEverything)
    phone.shields["lock"] = AppChoice(data: Data([1]), count: 6)
    #expect(lived.send(command)?.refusal == nil && !lived.isShut)
    #expect(!lived.book.isSetUp)
    lived.use(to: try lived.date(10, 1))
    #expect(!lived.isShut)
  }

  /// Whatever the lock knows, "It's urgent" leaves no shield of ours: neither an old one nor one the
  /// book says nothing about.
  @Test(arguments: [FakePhone.Saved.book, .newer, .unreadable, .earlier, .nothing, .nowhere])
  func urgentLeavesNoShield(saved: FakePhone.Saved) throws {
    for hour in [2, 14] {
      let (lived, phone) = try locked()
      lived.use(to: try lived.date(8, hour))
      phone.saved = saved
      phone.oldShut = true
      phone.shields["lock.19"] = AppChoice(data: Data([1]), count: 6)
      lived.send(.unlock(.urgent))
      #expect(phone.shields.isEmpty, "at \(hour)")
    }
  }

  /// The lock can't be asked. It works without a file, a timer or iPhone's list of timers. Only what
  /// the widget reads goes, because it would be wrong.
  @Test(arguments: [FakePhone.Saved.book, .newer, .unreadable, .nothing, .nowhere])
  func openingAllTouchesNothingElse(saved: FakePhone.Saved) throws {
    let (lived, phone) = try locked()
    phone.saved = saved
    (phone.oldShut, phone.canWrite, phone.hidesTimers) = (true, false, true)
    func others() -> [String: Data] { phone.files.filter { $0.key != LockFiles.answer } }
    let files = others()
    let timers = phone.timers.keys
    lived.run.openAll()
    #expect(phone.shields.isEmpty)
    #expect(others() == files && phone.timers.keys == timers)
  }

  /// A wake before the lock's own part of the deletion may shut them, and that part opens them. A wake
  /// after it finds nothing to lock by.
  @Test(arguments: wakes, [false, true])
  func afterOpeningAllADeletionLeavesThemOpen(wake: LockWake, wakesBefore: Bool) throws {
    let (lived, phone) = try locked()
    lived.run.openAll()
    if wakesBefore { lived.ask(nil, wake) }
    lived.send(.deleteEverything)
    #expect(!lived.isShut)
    lived.run.openAll()
    lived.ask(nil, wake)
    #expect(!lived.isShut && phone.timers.isEmpty && phone.files.isEmpty)
    lived.use(to: try lived.date(9, 1))
    #expect(!lived.isShut)
  }

  /// Stopped anywhere, it's finished by asking again, and in between no app is shut for good.
  @Test func cutOffAnywhereItCanBeFinished() throws {
    for steps in 0..<60 {
      let (lived, phone) = try locked()
      let other = Lived(copying: lived)
      let copy = try #require(other.phone as? MadeUpIPhone)
      for one in [phone, copy] { one.steps = steps }
      lived.send(.deleteEverything)
      other.send(.deleteEverything)
      let wasStopped = phone.steps.map { $0 < 0 } ?? false
      for one in [phone, copy] { one.steps = nil }
      lived.send(.deleteEverything)
      #expect(phone.files.isEmpty && phone.timers.isEmpty && !lived.isShut, "\(steps) steps")
      // Nobody asks again.
      other.use(to: try other.date(8, 7, 5))
      #expect(!other.isShut, "\(steps) steps")
      if !wasStopped { return }
    }
    Issue.record("it never finished")
  }

  @Test func theyCanSetItUpAgain() throws {
    let (lived, _) = try locked()
    lived.send(.deleteEverything)
    try lived.go(8, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([2]), count: 1)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(22), unlock: .init(6)))))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 22))
    #expect(lived.isShut && lived.broken() == nil && lived.book.nights.isEmpty)
  }
}
