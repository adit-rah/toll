import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules

extension WidgetAnswer {
  /// Whether its reader may believe it.
  func isGood(_ lived: Lived) -> Bool {
    from <= lived.now && lived.now < trueUntil && zone == lived.calendar.timeZone.identifier
  }
}

extension Lived {
  /// What the widget would say, against what's true now. Nil when that's the same, or it says nothing.
  func wrongAnswer(_ answer: WidgetAnswer?) -> String? {
    guard let answer, answer.isGood(self) else { return nil }
    let truth = WidgetAnswer(status, from: now, trueUntil: now, zone: answer.zone)
    return truth.status == answer.status
      ? nil : "the widget says \(answer.status) until \(answer.trueUntil), and it's \(status)"
  }
}

/// What the lock leaves for its widget.
struct AnswerTests {
  static let daytime = DaytimeLock(
    id: UUID(), name: "Study", weekdays: Set(1...7), from: .init(16), to: .init(16, 30))

  @Test func itSaysUntilWhenItsTrue() throws {
    let lived = try Lived.setUp()
    let open = try #require(lived.phone.answer)
    #expect(open.status.state == .open && open.isGood(lived))
    #expect(open.trueUntil == (try lived.date(7, 23, 10)))
    lived.use(to: try lived.date(8, 1))
    let locked = try #require(lived.phone.answer)
    #expect(locked.status.isLocked)
    // From here on "I'm up" is offered.
    #expect(locked.trueUntil == (try lived.date(8, 6)))
    lived.send(.unlock(.urgent))
    let urgent = try #require(lived.phone.answer)
    #expect(!urgent.status.isLocked && urgent.trueUntil == lived.now + 300)
    lived.send(.pause(.ill, until: try lived.date(12, 9)))
    lived.use(to: try lived.date(8, 14))
    let paused = try #require(lived.phone.answer)
    #expect(paused.status.state == .paused(.chosen, until: try lived.date(12, 9)))
    #expect(paused.trueUntil == (try lived.date(12, 9)))
  }

  @Test func theNightJustOverIsLeftAsWritten() throws {
    let lived = try Lived.setUp()
    #expect(lived.phone.answer?.lastNight == nil)
    lived.use(to: try lived.date(8, 7, 1))
    let morning = try #require(lived.phone.answer)
    #expect(
      morning.lastNight == Span(lock: try lived.date(7, 23, 10), unlock: try lived.date(8, 7)))
    #expect(morning.status.span?.lock == (try lived.date(8, 23, 10)))
  }

  @Test func aDaytimeLockIsAChangeToo() throws {
    let lived = try Lived.setUp()
    lived.send(.saveDaytime(Self.daytime))
    #expect(lived.phone.answer?.trueUntil == (try lived.date(7, 16)))
    lived.send(.skipDaytimeToday(Self.daytime.id))
    // It counts, though it's skipped: too soon only says less.
    #expect(lived.phone.answer?.trueUntil == (try lived.date(7, 16)))
    lived.use(to: try lived.date(7, 17))
    #expect(lived.phone.answer?.trueUntil == (try lived.date(7, 23, 10)))
  }

  /// The clock was set on into the usual hours, and the early lock kept its length. Once those are over
  /// it can be ended again.
  @Test func anEarlyLockAfterTheUsualOne() throws {
    let lived = try Lived.setUp(lock: .init(21), unlock: .init(5))
    lived.phone.ticks = Ticks(boot: "1", seconds: 0)
    lived.use(to: try lived.date(7, 18))
    lived.send(.lockNow(from: .app))
    lived.now += 4 * 3600
    lived.ask(nil)
    // In the first minutes of a lock it's asked again sooner.
    lived.now += 600
    lived.phone.ticks?.seconds += 600
    lived.ask(nil)
    guard case .locked(let locked) = lived.status.state else { return #expect(Bool(false)) }
    #expect(locked.early && locked.locksAgain == nil)
    let answer = try #require(lived.phone.answer)
    #expect(answer.trueUntil == (try lived.date(8, 5)) - LockNumbers.wait)
    lived.now = answer.trueUntil
    guard case .locked(let later) = lived.status.state else { return #expect(Bool(false)) }
    #expect(later.locksAgain == (try lived.date(8, 21)))
  }

  /// They moved one lock while paused, and the phone was off until its last minutes. It isn't coming,
  /// so the pause is what's true, at the first look as at the next.
  @Test func aMovedLockThatWasMissedInAPause() throws {
    let lived = try Lived.setUp()
    lived.send(.pause(.chosen, until: try lived.date(9, 12)))
    lived.send(.tonight(Span(lock: try lived.date(7, 23), unlock: try lived.date(8, 6))))
    lived.now = try lived.date(8, 5, 50)
    for _ in 0..<2 {
      lived.ask(nil)
      #expect(!lived.isShut)
      #expect(lived.status.state == .paused(.chosen, until: try lived.date(9, 12)))
    }
  }

  @Test func withNothingSetItStaysTrue() throws {
    let lived = Lived()
    try lived.go(7, 14)
    lived.begin()
    #expect(lived.phone.answer?.trueUntil == .distantFuture)
  }

  /// iPhone takes no timer, so nothing can lock. The widget has to be able to say so.
  @Test func refusedTimersAreSaid() throws {
    let lived = try Lived.setUp()
    lived.phone.refuses = { _ in true }
    lived.phone.timers = [:]
    lived.use(to: try lived.date(7, 22))
    lived.ask(nil)
    #expect(lived.status.state == .broken(.timersRefused))
    let answer = try #require(lived.phone.answer)
    #expect(answer.status.state == .broken(.timersRefused) && answer.isGood(lived))
    #expect(lived.wrongAnswer(answer) == nil)
    lived.phone.refuses = { _ in false }
    lived.ask(nil)
    #expect(lived.phone.answer?.status.state == .open)
  }

  /// It's said for as long as it takes to look again, which is when the file may open.
  @Test func aFileThatCantBeReadIsSaid() throws {
    let lived = Lived(onIPhone: true)
    try setUp(lived, 15)
    lived.phone.saved = .unreadable
    lived.ask(nil, .timer("midday", isStart: true))
    let answer = try #require(lived.phone.answer)
    #expect(answer.status.state == .broken(.filesUnusable) && answer.isGood(lived))
    #expect(lived.wrongAnswer(answer) == nil)
    #expect(answer.trueUntil == lived.now + LockNumbers.retry)
    lived.phone.saved = .nowhere
    lived.ask(nil)
    #expect(lived.phone.saved == .nowhere, "with no folder there's nowhere to write it")
  }

  @Test func aFileThatIsGoneIsSaid() throws {
    let lived = Lived(onIPhone: true)
    try setUp(lived, 15)
    lived.happens(.gone)
    lived.ask(nil, .timer("midday", isStart: true))
    let answer = try #require(lived.phone.answer)
    #expect(answer.status.state == .broken(.filesUnusable) && answer.isGood(lived))
    #expect(lived.wrongAnswer(answer) == nil)
  }

  /// A timer that iPhone still has calls after everything was deleted. Nothing is written again.
  @Test func afterDeletingNothingIsWritten() throws {
    let lived = Lived(onIPhone: true)
    try setUp(lived, 15)
    let timers = lived.phone.timers
    lived.send(.deleteEverything)
    lived.phone.timers = timers
    lived.ask(nil, .timer("midday", isStart: true))
    #expect(lived.phone.answer == nil)
  }

  /// Apps are still shut, so nobody may read that they can't be. Nothing is said.
  @Test func shutWithoutAFileSaysNothing() throws {
    let lived = Lived(onIPhone: true)
    try setUp(lived, 25)
    lived.phone.saved = .unreadable
    lived.ask(nil, .timer("midday", isStart: true))
    #expect(lived.isShut && lived.phone.answer == nil)
  }

  /// The lock time is past and nothing has locked. The hours are there to be said.
  @Test func aLockThatIsDueKeepsItsHours() throws {
    let lived = try Lived.setUp()
    let hours = Span(lock: try lived.date(7, 23, 10), unlock: try lived.date(8, 7))
    let now = hours.lock + 60
    #expect(lived.book.status(at: now, in: lived.calendar).state == .due)
    let answer = try #require(lived.book.answer(at: now, in: lived.calendar, isShut: false))
    #expect(answer.status.state == .due && answer.status.span == hours)
    #expect(answer.trueUntil > now && answer.trueUntil <= hours.unlock)
  }

  static let commands: [LockCommand] = [
    .lockNow(from: .app), .unlock(.urgent), .unlockForHelp, .unlock(.fiveMinutes), .skipTonight,
    .imUp,
    .pause(.chosen, until: nil),
    .setUsual(UsualHours(every: .init(lock: .init(22), unlock: .init(6)))),
    .saveDaytime(daytime), .deleteEverything,
  ]

  /// There's no room for a new one, and the old one is gone. The ways out still open everything.
  @Test(arguments: commands, [15, 25])
  func aFullDiskLeavesNone(_ command: LockCommand, hour: Int) throws {
    let lived = Lived(onIPhone: true)
    try setUp(lived, hour)
    #expect(lived.phone.answer != nil)
    lived.phone.canWrite = false
    let answer = lived.send(command)
    #expect(lived.phone.answer == nil)
    if command.isWayOut { #expect(answer?.refusal == nil && !lived.isShut) }
    lived.phone.canWrite = true
    lived.ask(nil)
    #expect((lived.phone.answer == nil) == (command == .deleteEverything))
    #expect(lived.wrongAnswer(lived.phone.answer) == nil)
  }

  /// The program is stopped after any step. What the widget finds then is nothing, or true.
  @Test(arguments: commands, [15, 25])
  func aStopAnywhereLeavesNothingOld(_ command: LockCommand, hour: Int) throws {
    let before = Lived(onIPhone: true)
    try setUp(before, hour)
    var nothing = 0
    for steps in 0..<120 {
      let lived = Lived(copying: before)
      lived.phone.steps = steps
      lived.send(command)
      let isDone = (lived.phone.steps ?? 0) >= 0
      lived.phone.steps = nil
      #expect(lived.wrongAnswer(lived.phone.answer) == nil, "after \(steps) steps")
      if lived.phone.answer == nil { nothing += 1 }
      if isDone { return #expect(nothing > 0) }
    }
    Issue.record("it never came to its end")
  }

  private func setUp(_ lived: Lived, _ hour: Int) throws {
    try lived.go(7, 14)
    lived.begin()
    lived.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    lived.use(to: try lived.date(7 + hour / 24, hour % 24))
  }

  /// A folder that lets nothing be taken away or written. The lock does all it can without it.
  @Test func theLockGoesOnWithoutIt() throws {
    let lived = Lived(onIPhone: true)
    try setUp(lived, 15)
    let phone = try #require(lived.phone as? MadeUpIPhone)
    phone.keepsAnswer = true
    lived.use(to: try lived.date(8, 1))
    #expect(lived.isShut && lived.broken() == nil)
    lived.send(.unlock(.urgent))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 8))
    #expect(!lived.isShut && lived.broken() == nil)
  }

  @Test func openingAllTakesItAway() throws {
    let lived = Lived(onIPhone: true)
    try setUp(lived, 25)
    lived.run.openAll()
    #expect(lived.phone.answer == nil && !lived.isShut)
  }

  @Test func itsWhereTheWidgetLooks() {
    #expect(WidgetAnswer.file == "kept/\(LockFiles.answer)")
  }

  /// No name, no reason, no friend, no place.
  @Test func itHoldsTimesOnly() throws {
    let lived = Lived(onIPhone: true)
    try setUp(lived, 15)
    let friend = UUID()
    lived.send(
      .savePlace(
        SavedPlace(
          id: UUID(), name: "Cabin", latitude: 45.5, longitude: 9, meters: 100, isHome: true)))
    lived.send(.saveDaytime(Self.daytime))
    lived.send(.turnIn(try lived.date(7, 22), with: friend))
    lived.use(to: try lived.date(7, 16, 5))
    let phone = try #require(lived.phone as? MadeUpIPhone)
    let text = String(decoding: try #require(phone.files[LockFiles.answer]), as: UTF8.self)
    for word in ["Study", "Cabin", "45.5", friend.uuidString] { #expect(!text.contains(word)) }
    #expect(phone.answer?.status.daytime.count == 1)
  }
}
