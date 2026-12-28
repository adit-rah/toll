import Foundation
import Promises
import StandIns
import Testing

@testable import LockRules

/// Every page is made and tried against the stand-in, so it has to answer as the lock does. Both are
/// asked the same things at the same moments. The stand-in's daytime locks and places never lock, so
/// they're left out.
struct SameAsTheStandInTests {
  /// What a page can see, but for what only one of them has: a version, and nights written down.
  struct Seen: Equatable, CustomStringConvertible {
    let state: String
    let span: Span?
    let tonight: Changed?
    let waiting: Waiting?
    let left: Int?
    let next: NextLock?
    let hoursOver: Span?
    let isNightsOwn: Bool?
    let refusal: LockAnswer.Refusal?

    var description: String {
      let hours = span.map { "\($0.lock.ISO8601Format())..\($0.unlock.ISO8601Format())" }
      return "\(state) \(hours ?? "-") \(tonight.map { "\($0)" } ?? "-") "
        + "next \(next.map { "\($0.starts.ISO8601Format())..\($0.ends.ISO8601Format())" } ?? "-") "
        + "\(hoursOver.map { "over \($0.unlock.ISO8601Format())" } ?? "") "
        + "\(isNightsOwn == true ? "own" : "") "
        + "\(waiting.map { "\($0)" } ?? "-") \(left ?? -1) \(refusal.map { "\($0)" } ?? "")"
    }

    init(_ status: LockStatus, _ refusal: LockAnswer.Refusal?) {
      state = "\(status.state)"
      span = status.span
      tonight = status.tonight
      waiting = status.waiting
      left = status.unlocksLeft
      next = status.next
      hoursOver = status.hoursOver
      isNightsOwn = status.isNightsOwn
      self.refusal = refusal
    }
  }

  static let hours: [(TimeOfDay, TimeOfDay)] = [
    (.init(23, 10), .init(7)), (.init(10, 30), .init(18)), (.init(6), .init(14)),
    (.init(2, 30), .init(10)),
  ]

  /// `SAME=300` for more.
  @Test(arguments: 0..<(LifeTests.environment["SAME"].flatMap { Int($0) } ?? 20))
  func theyAnswerTheSame(seed: Int) async throws {
    var dice = Dice(seed: UInt64(seed) &+ 100)
    let real = Lived()
    let standIn = StandInLock(People.losesTrack)
    #expect(real.calendar.timeZone == People.losesTrack.calendar.timeZone)
    try real.go(7, 0)
    real.now += Double(Int.random(in: 0..<1440, using: &dice)) * 60
    real.begin()
    real.ask(.choose(AppChoice(data: Data([1]), count: 6)))
    _ = await standIn.send(.deleteEverything, at: real.now)
    let (lock, unlock) = Self.hours[seed % Self.hours.count]
    var told: [String] = []
    for turn in 0..<150 {
      let shown = real.status.span ?? Span(lock: real.now + 3600, unlock: real.now + 30_000)
      let friend = UUID()
      let by = Double(Int.random(in: -14...14, using: &dice)) * 600
      let moved = lock.adding(10 * Int.random(in: -6...6, using: &dice))
      let commands: [LockCommand] = [
        .lockNow(from: .app), .lockNow(from: .app), .undo(from: .app), .endEarlyLock,
        .lockLater(shown.lock + by), .lockLater(shown.lock + abs(by)),
        .turnIn(shown.lock + by, with: friend), .skipTonight, .useUsualTonight,
        .tonight(Span(lock: shown.lock + by, unlock: shown.unlock - 1800)),
        .tonight(Span(lock: shown.lock - 14_400 + by, unlock: shown.lock - 7200 + by)),
        .unlock(.urgent), .unlock(.fiveMinutes), .unlockForHelp, .keepLocked, .lockAgain, .imUp,
        .pause(.chosen, until: nil), .resume, .resume,
        .setUsual(UsualHours(every: .init(lock: moved, unlock: unlock))),
      ]
      let command =
        turn == 0
        ? .setUsual(UsualHours(every: .init(lock: lock, unlock: unlock)))
        : commands[Int.random(in: 0..<commands.count, using: &dice)]
      let a = Seen(real.status, real.send(command)?.refusal)
      let would = standIn.would(command, at: real.now)
      let b = Seen(
        standIn.status(at: real.now), (await standIn.send(command, at: real.now)).refusal)
      let (c, d) = (Seen(real.status, nil), Seen(standIn.status(at: real.now), nil))
      #expect(would.refusal == b.refusal && Seen(would.status, nil) == d)
      let said = "\(command)".prefix(60)
      told.append("\(real.now.ISO8601Format()) \(said)\n  lock:     \(c)\n  stand-in: \(d)")
      guard a == b, c == d else {
        Issue.record(
          "\(lock.digits)-\(unlock.digits)\n  lock:     \(a)\n  stand-in: \(b)\n\(told.suffix(4).joined(separator: "\n"))"
        )
        return
      }
      let minutes = [1, 2, 7, 60, 240, 600].randomElement(using: &dice) ?? 1
      real.use(to: real.now + Double(Int.random(in: 1...minutes, using: &dice)) * 60)
    }
  }
}
