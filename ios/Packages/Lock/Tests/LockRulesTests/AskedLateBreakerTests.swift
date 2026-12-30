import Foundation
import Promises
import Synchronization
import Testing

@testable import LockDevice
@testable import LockRules

/// What was tapped seconds or minutes before the lock got to it.
struct AskedLateBreakerTests {
  static let day = UUID()
  /// 11:10 pm to 7:00 am, and two locks by day: 4 to 5 pm, and 6:30 to 9 am with an app of its own.
  static func lived() throws -> Lived {
    let lived = try Lived.setUp()
    lived.send(
      .saveDaytime(
        DaytimeLock(id: day, name: "", weekdays: Set(1...7), from: .init(16), to: .init(17))))
    let morning = UUID()
    lived.send(.choose(AppChoice(data: Data([2]), count: 1), for: morning))
    lived.send(
      .saveDaytime(
        DaytimeLock(id: morning, name: "", weekdays: Set(1...7), from: .init(6, 30), to: .init(9))))
    return lived
  }
  /// The phone is in use from the tap until the lock's turn.
  @discardableResult static func ask(
    _ lived: Lived, _ command: LockCommand, tapped: Date, turnAt now: Date,
    _ wake: LockWake = .app
  ) -> LockAnswer? {
    lived.use(to: now)
    return LockRun(lived.phone, in: lived.calendar, asked: tapped)
      .wake(wake, command, id: UUID(), at: now)?.answer
  }

  // MARK: Refused, and still wanted

  static let aboutTonight: [LockCommand] = [
    .skipTonight, .useUsualTonight, .turnIn(Date(timeIntervalSince1970: 1_796_702_400), with: day),
    .lockLater(Date(timeIntervalSince1970: 1_796_706_000)),
  ]
  /// 12 seconds go by, and in them a lock by day begins or ends. The night is hours away.
  @Test(arguments: aboutTonight, [16, 17])
  func aLockByDayIsNotTheNight(command: LockCommand, hour: Int) throws {
    let lived = try Self.lived()
    let tapped = try lived.date(7, hour - 1, 59, second: 50)
    let answer = Self.ask(lived, command, tapped: tapped, turnAt: tapped + 12)
    #expect(answer?.refusal == nil, "\(command)")
    if command == .skipTonight {
      lived.use(to: try lived.date(7, 23, 40))
      #expect(!lived.isShut, "locked in the night they skipped")
    }
  }

  /// "I'm up" at 6:29:50. A lock by day begins 10 seconds later, for one other app.
  @Test func upAsALockByDayBegins() throws {
    let lived = try Self.lived()
    let tapped = try lived.date(8, 6, 29, second: 50)
    lived.use(to: tapped)
    let answer = Self.ask(lived, .imUp, tapped: tapped, turnAt: tapped + 12)
    #expect(answer?.refusal == nil && lived.book.night == nil, "the night is still locked")
  }

  /// "Lock again" at 6:29:50, in the 5 minutes.
  @Test func lockAgainAsALockByDayBegins() throws {
    let lived = try Self.lived()
    let tapped = try lived.date(8, 6, 29, second: 50)
    lived.use(to: tapped - 90)
    lived.send(.unlock(.fiveMinutes))
    lived.use(to: tapped)
    #expect(!lived.isShut)
    let answer = Self.ask(lived, .lockAgain, tapped: tapped, turnAt: tapped + 12)
    #expect(answer?.refusal == nil && lived.isShut)
  }

  // MARK: Done, and no longer wanted

  /// "Undo" waited in the app. They undid it with a widget meanwhile, and locked by hand again later.
  @Test(arguments: [LockCommand.undo(from: .app), .endEarlyLock])
  func undoIsForItsOwnLock(command: LockCommand) throws {
    let lived = try Self.lived()
    try lived.go(7, 20, 30)
    lived.send(.lockNow(from: .app))
    let tapped = lived.now + 4
    lived.now += 6
    lived.send(.undo(from: .app), .tap)
    #expect(!lived.isShut)
    lived.use(to: lived.now + 1800)
    lived.send(.lockNow(from: .app), .tap)
    #expect(lived.isShut)
    Self.ask(lived, command, tapped: tapped, turnAt: lived.now + 60)
    lived.use(to: lived.now + 70)
    #expect(lived.isShut, "\(command) from half an hour ago opened the lock they just made")
  }

  // MARK: Time runs backwards

  /// iPhone calls up to 2 seconds before the moment, and the lock takes it for the moment. Another program
  /// looks half a second later, before the moment has come.
  @Test(arguments: [
    (15, 59, true), (16, 59, false), (23, 9, true), (30, 59, false), (23, 45, true),
  ])
  func aLookJustAfterACallThatCameEarly(hour: Int, minute: Int, isShut: Bool) throws {
    let lived = try Self.lived()
    for early in [1.9, 1, 0.2] {
      let one = Lived(copying: lived)
      let moment = try one.date(7 + hour / 24, hour % 24, minute) + 60
      if minute == 45 {
        one.use(to: moment - 300)
        one.send(.unlock(.urgent))
      }
      one.use(to: moment - 60)
      one.now = moment - early
      for call in one.phone.calls(at: moment) { one.run.wake(call, id: UUID(), at: one.now) }
      // At 7 am the app of the lock by day is still locked.
      let shut = one.phone.shut
      #expect(one.isShut == isShut || hour == 30)
      for later in [0.1, 0.5, 3, 30] {
        one.now = moment - early + later
        one.ask(nil)
        #expect(one.phone.shut == shut && one.broken() == nil, "\(early) before, \(later) after")
      }
    }
  }

  // MARK: One tap or two

  /// Nobody can read the lock's file. The way out that asks only iPhone answers the tap after a second, and
  /// the lock gets to it later. When the file can be read again there was one use.
  @Test(arguments: [2.0, 30, 100, 200]) func oneTapWithNoFile(late: TimeInterval) throws {
    let lived = try Self.lived()
    try lived.go(7, 23, 9)
    lived.use(to: try lived.date(7, 23, 40))
    let tapped = lived.now
    lived.phone.saved = .unreadable
    lived.phone.set([])
    let end = LockBook.endOfWayOut(tappedAt: tapped)
    #expect(
      LockBook.wayOutTimers(until: end, in: lived.calendar).contains { lived.phone.start($0) })
    lived.now = tapped + late
    LockRun(lived.phone, in: lived.calendar, asked: tapped)
      .wake(.app, .unlock(.urgent), id: UUID(), at: lived.now)
    lived.phone.saved = .book
    lived.now += 1
    lived.ask(nil)
    #expect(lived.book.note?.urgent == 1)
    #expect(!lived.isShut)
    lived.use(to: tapped + 361)
    #expect(lived.isShut, "open for longer than 5 minutes")
  }

  enum By: CaseIterable { case lock, bare }
  /// Two real taps, each heard by both. Apps lock 5 minutes after the second.
  @Test(arguments: [0.0, 0.3, 30, 59, 60, 61, 120, 290], By.allCases)
  func twoTaps(apart: TimeInterval, first: By) throws {
    let lived = try Self.lived()
    lived.use(to: try lived.date(7, 23, 40))
    func tap(_ at: Date, first: By) {
      lived.now = at
      for by in first == .lock ? [By.lock, .bare] : [.bare, .lock] {
        lived.now += 1
        if by == .lock {
          LockRun(lived.phone, in: lived.calendar, asked: at)
            .wake(.app, .unlock(.urgent), id: UUID(), at: lived.now)
        } else {
          lived.phone.set([])
          let end = LockBook.endOfWayOut(tappedAt: at)
          _ = LockBook.wayOutTimers(until: end, in: lived.calendar)
            .contains { lived.phone.start($0) }
        }
        #expect(!lived.isShut)
      }
    }
    let one = lived.now + 0.4
    tap(one, first: first)
    if apart > 2 { lived.use(to: one + apart) }
    tap(one + apart, first: first)
    // With the bare one first, a second tap within a minute counts as the first.
    if first == .lock || apart > 60 { #expect(lived.book.note?.urgent == (apart < 1 ? 1 : 2)) }
    lived.use(to: one + apart + 280)
    #expect(!lived.isShut)
    lived.use(to: one + apart + 370)
    #expect(lived.isShut && lived.broken() == nil)
    lived.use(to: one + 3 * 3600)
    #expect(lived.isShut)
  }
}

/// The clock, and the seconds nobody can set.
@Suite(.serialized) struct LateClockBreakerTests {
  /// "It's urgent" on a locked app waits a moment for another program, and in that moment the clock is set 10
  /// minutes on. Not a second of the wait was long.
  @Test(arguments: [LockCommand.unlock(.urgent), .unlockForHelp])
  func theClockIsSetWhileTheyWait(command: LockCommand) async throws {
    let (phone, _, day) = try await StaleMemoryBreakerTests.setUp()
    let (night, gate) = (day + 9 * 3600 + 2400, Gate())
    defer { gate.open() }
    let monitor = phone.program(OneAtATime(), isApp: false)
    phone.within { $0.now = night }
    await monitor.ask(nil, .tap, at: night)
    #expect(phone.within { !$0.shields.isEmpty })
    let button = phone.program(OneAtATime(), isApp: false) { gate.pass() }
    let tap = Task { await button.ask(command, .tap, at: night) }
    // After a second it goes past the lock, and waits here too to say that it's over. On a busy computer that's
    // before anyone looks.
    _ = await gate.isReached()
    #expect(gate.held >= 1)
    phone.within { $0.now = night + (command == .unlockForHelp ? 4000 : 600) }
    gate.open()
    let answer = await tap.value
    #expect(answer?.refusal == nil && phone.within { $0.shields.isEmpty }, "still locked")
  }

  /// The app is held up between reading the phone's own seconds and reading the clock: it asks iPhone about
  /// access there. One second here is 10 minutes on the made-up phone.
  @Test func heldUpBetweenTheTwo() async throws {
    let (phone, _, day) = try await StaleMemoryBreakerTests.setUp()
    let night = day + 9 * 3600 + 2400
    let real = try #require(PhoneClock.ticks()).seconds
    @Sendable func time(_ seconds: Double) -> Date { night + (seconds - real) * 600 }
    let isSlow = Mutex(false)
    let app = LockHere.madeUp(
      phone: nil,
      access: {
        if isSlow.withLock({ $0 }) { Thread.sleep(forTimeInterval: 1) }
        return .allowed
      }, lastBook: LastBook(phone.used), alone: { $0() },
      make: { (known: PhoneLock.Known, last: LastBook?) -> PhoneLock? in
        var known = known
        known.ticks = known.ticks.map { .init(boot: "0", seconds: $0.seconds * 600) }
        return PhoneLock(
          phone, phone, in: .current, known, lastBook: last,
          clock: { time(PhoneClock.ticks()?.seconds ?? 0) })
      })
    await app.ask(nil, at: night)
    let end = try #require(app.book.night?.span.unlock)
    isSlow.withLock { $0 = true }
    await app.ask(nil, at: night)
    let now = try #require(app.book.night?.span.unlock)
    #expect(
      abs(now.timeIntervalSince(end)) < 60, "locked for \(now.timeIntervalSince(end)) s longer")
  }
}
