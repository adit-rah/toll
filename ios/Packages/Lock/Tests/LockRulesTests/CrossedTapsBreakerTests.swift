import Foundation
import Promises
import Synchronization
import Testing

@testable import LockDevice
@testable import LockRules

/// Two taps that the lock hears in the wrong order, or one it hears after something else has changed.
struct CrossedTapsBreakerTests {
  static let id = LateLifeBreakerTests.id
  /// In use until then.
  private static func at(_ day: Int, _ hour: Int, _ minute: Int, _ second: Int = 0) throws -> Lived
  {
    let lived = try LateLifeBreakerTests.lived()
    LateLifeBreakerTests.use(
      lived, for: try lived.date(day, hour, minute, second: second).timeIntervalSince(lived.now))
    return lived
  }
  @discardableResult private static func hear(
    _ lived: Lived, _ command: LockCommand, _ ago: TimeInterval, _ wake: LockWake = .app
  ) -> LockAnswer? {
    LockRun(lived.phone, in: lived.calendar, asked: lived.now - ago)
      .wake(wake, command, id: UUID(), at: lived.now)?.answer
  }
  private static func go(_ lived: Lived, _ seconds: TimeInterval) {
    LateLifeBreakerTests.use(lived, for: seconds)
  }

  // MARK: The older one undoes the newer

  /// In the app they tapped "Lock again" for an opening that was nearly over. The lock hears it minutes
  /// later, when "It's urgent" on a locked app has just opened apps again.
  @Test(arguments: [LockCommand.unlock(.urgent), .unlockForHelp])
  func anOldLockAgainEndsANewWayOut(wayOut: LockCommand) throws {
    let lived = try Self.at(7, 23, 40)
    lived.send(.unlock(.urgent), .tap)
    Self.go(lived, 280)
    let tapped = lived.now
    Self.go(lived, 60)
    #expect(lived.isShut)
    lived.send(wayOut, .tap)
    #expect(!lived.isShut)
    Self.go(lived, 20)
    Self.hear(lived, .lockAgain, lived.now.timeIntervalSince(tapped))
    #expect(!lived.isShut, "locked by a tap from before the way out")
  }
  /// "Keep it locked" was about an earlier wait.
  @Test func anOldKeepLockedEndsANewWait() throws {
    let lived = try Self.at(7, 23, 40)
    lived.send(.unlock(.fiveMinutes))
    Self.go(lived, 20)
    let tapped = lived.now
    Self.go(lived, 1200)
    lived.send(.unlock(.fiveMinutes))
    Self.go(lived, 10)
    Self.hear(lived, .keepLocked, lived.now.timeIntervalSince(tapped))
    Self.go(lived, 60)
    #expect(!lived.isShut)
  }
  /// An older choice about tonight is heard after a newer one.
  @Test(arguments: [
    [LockCommand.skipTonight, .useUsualTonight], [.useUsualTonight, .skipTonight],
    [.skipTonight, .lockNow(from: .app)],
  ])
  func theNewerChoiceWins(two: [LockCommand]) throws {
    let right = try Self.at(7, 20, 0)
    let wrong = Lived(copying: right)
    for command in two { right.send(command) }
    Self.go(wrong, 1200)
    wrong.send(two[1])
    Self.go(wrong, 60)
    Self.hear(wrong, two[0], 1260)
    Self.go(right, 4 * 3600)
    Self.go(wrong, right.now.timeIntervalSince(wrong.now))
    func check() {
      #expect(wrong.isShut == right.isShut, "\(two[0]) came late and won over \(two[1])")
    }
    // The usual times are no choice, so nothing in the file says when they were asked for.
    if two == [.skipTonight, .useUsualTonight] {
      withKnownIssue { check() }
    } else {
      check()
    }
  }

  /// "Undo" got to the lock before its "Lock now" did.
  @Test func undoBeforeItsLock() throws {
    let lived = try Self.at(7, 21, 0)
    let first = Self.hear(lived, .undo(from: .app), 1)
    let second = Self.hear(lived, .lockNow(from: .app), 4)
    #expect(first?.refusal == .nothingToUndo && second?.refusal == nil)
    // Nobody can tell it from a lock they do want, and "Undo" is still there.
    let again = lived.send(.undo(from: .app))
    #expect(again?.refusal == nil && !lived.isShut)
  }
  @Test func lockNowTwice() throws {
    for newerFirst in [false, true] {
      let lived = try Self.at(7, 21, 0)
      Self.hear(lived, .lockNow(from: .app), newerFirst ? 20 : 30)
      Self.hear(lived, .lockNow(from: .app), newerFirst ? 30 : 20)
      #expect(lived.isShut && lived.broken() == nil)
      #expect(Self.hear(lived, .undo(from: .app), 5)?.refusal == nil && !lived.isShut)
      Self.go(lived, 1800)
      #expect(!lived.isShut)
    }
  }
  @Test func upAndSkip() throws {
    for upFirst in [false, true] {
      let lived = try Self.at(8, 6, 20)
      let (up, skip) = (LockCommand.imUp, LockCommand.skipTonight)
      let one = Self.hear(lived, upFirst ? up : skip, upFirst ? 30 : 20)
      let other = Self.hear(lived, upFirst ? skip : up, upFirst ? 20 : 30)
      #expect(other?.refusal == nil && (one?.refusal == nil) == upFirst)
      #expect(lived.book.night == nil)
      Self.go(lived, 17 * 3600 + 1800)
      #expect(lived.isShut == !upFirst)
    }
  }
  @Test func urgentAndLockAgain() throws {
    let lived = try Self.at(7, 23, 40)
    Self.hear(lived, .lockAgain, 5)
    Self.hear(lived, .unlock(.urgent), 20)
    #expect(!lived.isShut)
    Self.go(lived, 360)
    #expect(lived.isShut && lived.broken() == nil)
  }

  // MARK: Still wanted

  /// A pause was heard after half a minute. "Lock now" came after it, and was tapped while it waited.
  @Test func lockNowWhileAPauseWaits() throws {
    let lived = try Self.at(7, 21, 0)
    Self.hear(lived, .pause(.away, until: nil), 30)
    lived.now += 1
    let answer = Self.hear(lived, .lockNow(from: .app), 15)
    #expect(answer?.refusal == nil)
    #expect(lived.isShut, "said \(String(describing: answer?.status.state))")
  }
  /// Hours for a night to come, sent in the evening before and heard the next morning.
  @Test func hoursForALaterNight() throws {
    let lived = try Self.at(7, 22, 0)
    let tomorrow = Span(lock: try lived.date(8, 22), unlock: try lived.date(9, 6))
    let now = Lived(copying: lived)
    #expect(now.send(.tonight(tomorrow))?.refusal == nil)
    Self.go(lived, 10 * 3600)
    let answer = Self.hear(lived, .tonight(tomorrow), 10 * 3600)
    #expect(answer?.refusal == nil)
  }
  /// iPhone puts its clock right by a few seconds now and then. They lock by hand, and at once undo it.
  @Test(arguments: [LockCommand.undo(from: .app), .undo(from: .widget), .endEarlyLock])
  func theClockTakesAStepBack(command: LockCommand) throws {
    let lived = try Self.at(7, 21, 0)
    lived.send(.lockNow(from: .app))
    lived.now += 3 - 5
    lived.phone.ticks?.seconds += 3
    #expect(lived.send(command)?.refusal == nil)
    Self.go(lived, 70)
    #expect(!lived.isShut)
  }
  /// The same in a lock made by hand an hour ago, with the clock put back by hours or on.
  @Test(arguments: [-7200.0, -1800, -59, -30, 30, 600, 1200])
  func endedAfterTheClockWasSet(by: TimeInterval) throws {
    let lived = try Self.at(7, 20, 0)
    lived.send(.lockNow(from: .app))
    Self.go(lived, 600)
    lived.now += by
    lived.hear()
    guard lived.isShut else { return }
    #expect(lived.send(.endEarlyLock)?.refusal == nil)
    Self.go(lived, 70)
    #expect(!lived.isShut)
  }

  // MARK: The edges

  @Test func edges() throws {
    let lived = try Self.at(7, 21, 0)
    for (wait, isDone) in [(59.0, true), (61, true), (600, true), (600.5, false), (601, false)] {
      let one = Lived(copying: lived)
      #expect((Self.hear(one, .lockNow(from: .app), wait)?.refusal == nil) == isDone)
      #expect(one.isShut == isDone)
    }
    // From just before noon, for the evening that's ahead, and at its end.
    let morning = try Self.at(8, 11, 59, 30)
    #expect(Self.hear(Lived(copying: morning), .skipTonight, 45)?.refusal == nil)
    #expect(Self.hear(Lived(copying: morning), .skipTonight, 3600)?.refusal == nil)
    let after = try Self.at(8, 12, 0, 30)
    for wait in [31.0, 61, 7200] {
      let one = Lived(copying: after)
      #expect(Self.hear(one, .skipTonight, wait)?.refusal == nil)
      Self.go(one, 12 * 3600)
      #expect(!one.isShut, "\(wait)")
    }
    for (second, isDone) in [(-1.0, false), (0, true), (1, true)] {
      // Tapped as the night ends. The next one is what they mean from then on.
      let one = try Self.at(8, 7, 1, 10)
      let tap = try one.date(8, 7) + second
      #expect(
        (Self.hear(one, .skipTonight, one.now.timeIntervalSince(tap))?.refusal == nil) == isDone)
    }
  }
}

/// A tap that's old when the lock is given it: only the clock can say how old.
@Suite(.serialized) struct OldTapBreakerTests {
  @Test(
    arguments: [
      LockCommand.unlock(.urgent), .unlock(.fiveMinutes), .unlockForHelp, .lockNow(from: .app),
    ],
    [-7200.0, -600, 0, 600, 7200])
  func fromANote(command: LockCommand, clock: TimeInterval) async throws {
    let (phone, _, day) = try await StaleMemoryBreakerTests.setUp()
    let monitor = phone.program(OneAtATime(), isApp: false)
    let isLock = command == .lockNow(from: .app)
    let tapped = day + (isLock ? 7 * 3600 : 9 * 3600 + 2400)
    phone.goes(to: tapped)
    await monitor.ask(nil, .tap, at: tapped)
    #expect(phone.within { $0.shields.isEmpty } == isLock)
    // A minute and a half later, and somebody set the clock.
    phone.goes(to: tapped + 90)
    phone.within { $0.now += clock }
    let app = phone.program(OneAtATime(), isApp: true)
    let answer = await app.ask(command, at: tapped)
    await app.isDone()
    let shut = phone.within { !$0.shields.isEmpty }
    #expect(
      phone.within { LockRun($0 as FakePhone, in: .current).status(at: $0.now).isLocked } == shut)
    // Set back, it's a tap from just now. Set on, it's older than it is.
    let lasts: TimeInterval =
      switch command {
      case .unlockForHelp: 3600
      case .unlock(.fiveMinutes): 360
      case .unlock: 300
      default: 601
      }
    let isDone = max(0, 90 + clock) < lasts
    #expect((answer?.refusal == nil) == isDone)
    // "5 minutes" has its minute to wait yet.
    let isOpening = isDone && (command != .unlock(.fiveMinutes) || clock == 0)
    #expect(shut == (isLock ? isDone : !isOpening))
  }

  #if canImport(Darwin)
    /// Whoever waits for the lock's file gets it in the order they came, also in one program.
    @Test func theFileIsGivenInOrder() async throws {
      let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
      defer { try? FileManager.default.removeItem(at: folder) }
      let shared = SharedFolder(at: folder)
      _ = shared.put(Data([1]), at: LockFiles.book)
      let order = Mutex<[Int]>([])
      let gate = Gate()
      defer { gate.open() }
      Thread.detachNewThread { shared.alone { gate.pass() } }
      #expect(await gate.isReached())
      for number in 0..<12 {
        Thread.detachNewThread { shared.alone { order.withLock { $0.append(number) } } }
        try await Task.sleep(for: .milliseconds(40))
      }
      gate.open()
      for _ in 0..<500 where order.withLock({ $0.count }) < 12 {
        try await Task.sleep(for: .milliseconds(10))
      }
      let came = order.withLock { $0 }
      #expect(came == Array(0..<12), "\(came)")
    }
  #endif
}
