import Foundation
import Promises
import StandIns
import Testing

@testable import LockRules

/// iPhone sets its own clock now and then, by a second or by an hour. Whatever someone chose holds until
/// the lock it's about is over: compared with the same phone whose clock never moved.
struct ClockStepTests {
  static let study = UUID()

  static func choices(_ lived: Lived, _ dice: inout Dice) -> [LockCommand] {
    let next = lived.status.span ?? Span(lock: lived.now + 3600, unlock: lived.now + 30_000)
    let by = Double(Int.random(in: -12...12, using: &dice)) * 600
    let from = TimeOfDay(minutes: 10 * Int.random(in: 0..<144, using: &dice))
    let lock = TimeOfDay(23).adding(10 * Int.random(in: -12...12, using: &dice))
    return [
      .lockLater(next.lock + abs(by)), .turnIn(next.lock + by, with: UUID()), .skipTonight,
      .tonight(Span(lock: next.lock + by, unlock: next.unlock - 1800)), .useUsualTonight,
      .pause(.chosen, until: nil), .pause(.chosen, until: lived.now + 40_000 + by), .resume,
      .setUsual(UsualHours(every: .init(lock: lock, unlock: .init(7).adding(Int(by / 60))))),
      .saveDaytime(
        DaytimeLock(
          id: study, name: "", weekdays: Set(1...7), from: from, to: from.adding(120))),
      .skipDaytimeToday(study), .imUp, .lockNow(from: .app), .undo(from: .app), .unlock(.urgent),
      .unlockForHelp,
      .unlock(.fiveMinutes),
    ]
  }

  /// Lived again every time: a night came back after what was chosen for it was over.
  private static let kept = [833]
  private static let seeds = LifeTests.environment["STEPS"].flatMap { Int($0) } ?? 100

  /// `STEPS=2000` for more.
  @Test(arguments: Set(0..<seeds).union(kept).sorted())
  func whatTheyChoseHolds(seed: Int) throws {
    var dice = Dice(seed: UInt64(seed) &+ 4000)
    let lived = try Lived.setUp()
    lived.now += Double(Int.random(in: 0..<86_400, using: &dice))
    lived.phone.ticks = Ticks(boot: "1", seconds: 0)
    lived.ask(nil)
    var told: [String] = []
    for _ in 0..<12 {
      let command = try #require(Self.choices(lived, &dice).randomElement(using: &dice))
      lived.send(command)
      told.append("\(lived.now.ISO8601Format()) \(command) -> \(lived.status.state)")
      // A moment or a while after it.
      go(lived, to: lived.now + Double(Int.random(in: 0...3, using: &dice)))
      let still = Lived(copying: lived)
      let from = lived.now
      let size = Double(Int.random(in: 1...3600, using: &dice))
      let step = Bool.random(using: &dice) ? size : -(Bool.random(using: &dice) ? size : 2)
      lived.now += step
      lived.ask(nil)
      told.append("steps by \(step) -> \(lived.status.state)")
      if let wrong = compare(lived, still, from, step) {
        Issue.record("\(seed): \(wrong)\n\(told.suffix(8).joined(separator: "\n"))")
        return
      }
      go(lived, to: lived.now + Double(Int.random(in: 60...50_000, using: &dice)))
    }
  }

  /// Up to 60 minutes back it's the same lock, and apps that were left open stay open. From 60 minutes
  /// and 1 second on, the clock had been wrong, and tonight's lock is still to come.
  @Test(arguments: [(3599.0, false), (3600, false), (3601, true)])
  func anHourBackIsAStepAndASecondMoreIsPutRight(back: Double, locks: Bool) throws {
    let lived = try Lived.setUp(lock: .init(23, 50))
    lived.use(to: try lived.date(7, 23, 20))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))))
    #expect(!lived.isShut)
    lived.now -= back
    lived.ask(nil)
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 1))
    #expect(lived.isShut == locks && lived.broken() == nil)
    lived.use(to: try lived.date(9, 1))
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// Hours that were over don't come twice, also when they were only saved after their end.
  @Test(arguments: [TimeOfDay(13, 40), .init(13, 15)])
  func whatWasOverStaysOver(from: TimeOfDay) throws {
    let lived = try Lived.setUp()
    let lock = DaytimeLock(
      id: Self.study, name: "", weekdays: Set(1...7), from: from, to: from.adding(15))
    lived.send(.saveDaytime(lock))
    lived.now -= 1800
    lived.ask(nil)
    lived.use(to: try lived.date(7, 14, 30))
    #expect(!lived.isShut && lived.book.daytimeOn.isEmpty)
    #expect(!lived.book.skippedToday.contains { $0.until > lived.now })
    lived.use(to: try lived.date(8, 13, 45))
    #expect(lived.isShut == (from == .init(13, 40)))
  }

  /// Nil when they're the same. Both go on for a day and a half on copies.
  private func compare(_ moved: Lived, _ still: Lived, _ from: Date, _ step: Double) -> String? {
    let isOn = still.book.isAnythingOn
    if step < 0 || isOn, moved.isShut != still.isShut { return "it's shut: \(moved.isShut)" }
    // Under a minute isn't told apart from noise, so an unlock can last those few seconds longer.
    let isNoise = step < 0 && -step <= LockNumbers.clockMoved
    let open = moved.book.unlock.map { $0.locksAgain.timeIntervalSince(moved.now) } ?? 0
    let most: TimeInterval = moved.book.unlock?.isForHelp == true ? 3600 : 300
    if !(isNoise && (most...most - step) ~= open), let wrong = moved.broken() { return wrong }
    let moved = Lived(copying: moved)
    let still = Lived(copying: still)
    // A lock that's on lasts as long as it did, so by the clock it ends that much earlier or later. So
    // does an hour of help that the next lock waits for.
    if isOn || still.book.unlock != nil { return nil }
    while moved.now < from {
      go(moved, to: min(from, moved.now + 600))
      if moved.isShut { return "it locked at \(moved.now)" }
    }
    go(still, to: moved.now)
    let end = moved.now + 130_000
    while moved.now < end {
      if moved.isShut != still.isShut { return "at \(moved.now) it's shut: \(moved.isShut)" }
      for one in [moved, still] { go(one, to: one.now + 900) }
    }
    return nil
  }

  /// In use, and the phone's own seconds go on too.
  private func go(_ lived: Lived, to date: Date) {
    while lived.now < date {
      let next = min(date, lived.now + 300)
      lived.phone.ticks?.seconds += next.timeIntervalSince(lived.now)
      lived.now = next
      lived.hear()
    }
  }
}
