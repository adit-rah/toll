import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

/// A change that lasts is answered before every timer is set, and the app may end right then.
struct AnswerFirstTests {
  static let study = UUID()
  static func commands(_ lived: Lived) throws -> [LockCommand] {
    [
      .choose(AppChoice(data: Data([2]), count: 4)),
      .refresh(AppChoice(data: Data([2]), count: 6)),
      .setUsual(UsualHours(every: .init(lock: .init(22, 10), unlock: .init(6)))),
      .setUsual(
        UsualHours(
          weeknights: .init(lock: .init(21, 40), unlock: .init(6)),
          weekend: .init(lock: .init(23, 50), unlock: .init(8)))),
      .setRules(NightRules(unlocksAWeek: 1)),
      .saveDaytime(
        DaytimeLock(
          id: study, name: "", weekdays: Set(1...7), from: .init(16), to: .init(17, 30))),
      .deleteDaytime(study),
      .savePlace(
        SavedPlace(id: study, name: "", latitude: 0, longitude: 0, meters: 1, isHome: true)),
      .pause(.chosen, until: try lived.date(8, 12)), .resume,
    ]
  }
  enum Next: CaseIterable { case nothing, app, place }

  /// How it goes from there until noon the next day, on the minute.
  private func states(_ lived: Lived) throws -> [Bool] {
    var all: [Bool] = []
    while lived.now < (try lived.date(8, 12)) {
      lived.use(to: lived.now + 300)
      if let wrong = lived.broken() { Issue.record("\(wrong) at \(lived.now)") }
      all.append(lived.isShut)
    }
    return all
  }

  /// Only the timers that are there wake the lock after that, or the app opens again.
  @Test(arguments: 0..<10, Next.allCases)
  func theAppEndsRightAfterItsAnswer(which: Int, next: Next) throws {
    func live(first: Bool) throws -> ([Bool], Set<String>) {
      let lived = Lived(onIPhone: which % 2 == 0)
      try lived.go(7, 14)
      lived.begin()
      lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
      lived.ask(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
      if which == 6 { lived.ask(try Self.commands(lived)[5]) }
      if which == 9 { lived.ask(.pause(.chosen, until: nil)) }
      lived.answersFirst = first
      #expect(lived.ask(try Self.commands(lived)[which])?.refusal == nil)
      lived.answersFirst = false
      if first {
        if next == .app { lived.ask(nil) }
        if next == .place { lived.ask(nil, .place) }
      }
      let all = try states(lived)
      return (all, Set(lived.phone.timers.keys))
    }
    let (first, whole) = (try live(first: true), try live(first: false))
    #expect(first.0 == whole.0 && first.1 == whole.1)
  }

  /// The very first times: there's no timer from before, so the next lock's is set before the answer.
  @Test func atTheEndOfSetupTheNextLockComes() throws {
    let lived = Lived()
    try lived.go(7, 14)
    lived.begin()
    lived.answersFirst = true
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    let answer = lived.ask(
      .setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    lived.answersFirst = false
    #expect(answer?.refusal == nil && lived.isUnfinished)
    #expect(Set(lived.phone.timers.keys) == ["night.2310-0700"])
    // The app never comes back.
    lived.use(to: try lived.date(7, 23, 10))
    #expect(lived.isShut && lived.broken() == nil && lived.phone.timers.count > 1)
    lived.use(to: try lived.date(8, 7))
    #expect(!lived.isShut)
  }

  /// iPhone doesn't take the one timer that matters, so everything is tried, and the answer says it.
  @Test func aRefusedTimerIsToldAtOnce() throws {
    let lived = Lived()
    try lived.go(7, 14)
    lived.begin()
    lived.answersFirst = true
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.phone.refuses = { $0.name.hasPrefix("night.") }
    let answer = lived.ask(
      .setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    #expect(answer?.status.state == .broken(.timersRefused) && !lived.isUnfinished)
  }

  /// With something locked, or opening for a while, nothing is left for later.
  @Test func whileLockedEverythingIsDoneFirst() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(7, 23, 11))
    lived.answersFirst = true
    for command in try Self.commands(lived) + [.unlock(.fiveMinutes), .unlock(.urgent)] {
      lived.ask(command)
      #expect(!lived.isUnfinished && lived.broken() == nil, "\(command)")
    }
  }

  /// "Lock apps now", the ways out and everything about tonight are never answered early.
  @Test func onlyWhatLastsIsAnsweredEarly() throws {
    let lived = try Lived.setUp()
    lived.answersFirst = true
    for command: LockCommand in [
      .skipTonight, .useUsualTonight, .lockLater(try lived.date(7, 23, 40)), .lockNow(from: .app),
      .undo(from: .app),
    ] {
      lived.ask(command)
      #expect(!lived.isUnfinished, "\(command)")
    }
  }

  /// The program is stopped after any step of the change, or of the look that follows it.
  @Test(arguments: 0..<10) func stoppedAnywhere(which: Int) throws {
    for steps in 0..<60 {
      let lived = try Lived.setUp()
      if which == 6 { lived.send(try Self.commands(lived)[5]) }
      if which == 9 { lived.send(.pause(.chosen, until: nil)) }
      lived.phone.steps = steps
      lived.answersFirst = true
      lived.ask(try Self.commands(lived)[which])
      if lived.isUnfinished { lived.ask(nil) }
      lived.answersFirst = false
      let wasStopped = lived.phone.steps.map { $0 < 0 } ?? false
      lived.phone.steps = nil
      lived.skip(to: try lived.date(7, 15))
      lived.ask(nil)
      #expect(lived.broken() == nil)
      let wanted = lived.book.wantedTimers(at: lived.now, in: lived.calendar).map(\.name)
      #expect(Set(wanted) == Set(lived.phone.timers.keys), "\(steps) steps")
      if !wasStopped { return }
    }
    Issue.record("it never finished")
  }

  /// As the app has it: the rest is set by itself right after.
  @Test func theAppSetsTheRestByItself() async throws {
    let (phone, lock, now) = try await CallsTests.setUp()
    await lock.ask(
      .setUsual(UsualHours(every: .init(lock: .init(22, 10), unlock: .init(6)))), at: now + 5)
    await lock.isDone()
    let wanted = lock.book.wantedTimers(at: now + 5, in: .current).map(\.name)
    #expect(phone.within { Set($0.timers.keys) } == Set(wanted))
  }
}
