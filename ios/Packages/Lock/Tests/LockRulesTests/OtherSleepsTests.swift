import Foundation
import Promises
import StandIns
import Testing

@testable import LockRules

/// Hours chosen for one night take away that night's usual lock, and no other: not another sleep on the
/// same day, not the next day's, and no daytime lock.
struct OtherSleepsTests {
  private func hours(_ lock: TimeOfDay, _ unlock: TimeOfDay) -> UsualHours {
    UsualHours(every: .init(lock: lock, unlock: unlock))
  }

  /// When apps were shut, on the quarter hour.
  private func shut(_ lived: Lived, until end: Date) -> [Date] {
    var all: [Date] = []
    while lived.now < end {
      lived.use(to: lived.now + 900)
      #expect(lived.broken() == nil)
      if lived.isShut { all.append(lived.now) }
    }
    return all
  }

  /// Someone who sleeps by day, with the usual lock on either side of noon, chooses to lock earlier. The
  /// next day's comes at its usual time, whatever became of this one.
  @Test(
    arguments: [TimeOfDay(10), .init(11, 45), .init(12), .init(12, 15), .init(14)], [true, false])
  func sleepingByDay(usual: TimeOfDay, phoneOff: Bool) throws {
    let lived = try Lived.setUp(lock: usual, unlock: usual.adding(420))
    let first = try lived.date(9, 0).addingTimeInterval(Double(usual.minutes) * 60)
    lived.use(to: first - 6 * 3600)
    // Over before the usual lock would have begun.
    let chosen = Span(lock: first - 5 * 3600, unlock: first - 3600)
    #expect(lived.send(.tonight(chosen))?.refusal == nil)
    if phoneOff { lived.skip(to: chosen.unlock + 900) }
    let all = shut(lived, until: first + 86_400 + 3600)
    #expect(!all.contains { $0 > chosen.unlock && $0 < first + 86_400 }, "\(all)")
    #expect(all.contains(first + 86_400 + 1800), "the next day's")
    #expect(all.contains(chosen.lock + 1800) != phoneOff)
  }

  /// Two usual locks on one day: one night's ends the morning, the next one's begins after noon.
  @Test(arguments: [true, false]) func twoSleepsOnOneDay(phoneOff: Bool) throws {
    let lived = try Lived.setUp()
    var usual = hours(.init(23, 10), .init(7))
    // Monday's night is slept on Tuesday from 9:00 am, and Tuesday's from 1:00 pm.
    usual.byWeekday[2] = .init(lock: .init(9), unlock: .init(12, 30))
    usual.byWeekday[3] = .init(lock: .init(13), unlock: .init(18))
    lived.send(.setUsual(usual))
    lived.use(to: try lived.date(8, 4))
    let chosen = Span(lock: try lived.date(8, 5), unlock: try lived.date(8, 8))
    #expect(lived.send(.tonight(chosen))?.refusal == nil)
    if phoneOff { lived.skip(to: try lived.date(8, 8, 15)) }
    let all = shut(lived, until: try lived.date(8, 20))
    let next = try lived.date(8, 13)
    #expect(!all.contains { $0 > chosen.unlock && $0 < next }, "\(all)")
    #expect(all.contains(next + 1800) && all.contains(next + 4.75 * 3600), "\(all)")
  }

  /// New usual times, set while the chosen lock is on: a change of shift. The sleep they're for isn't
  /// the one that was chosen.
  @Test(arguments: [true, false]) func aChangeOfShift(phoneOff: Bool) throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(7, 20))
    lived.send(.tonight(Span(lock: try lived.date(7, 22), unlock: try lived.date(8, 4))))
    lived.use(to: try lived.date(7, 23))
    #expect(lived.isShut)
    lived.send(.setUsual(hours(.init(10), .init(17))))
    if phoneOff { lived.skip(to: try lived.date(8, 9, 30)) }
    let all = shut(lived, until: try lived.date(8, 18))
    let (over, lock) = (try lived.date(8, 4), try lived.date(8, 10))
    #expect(!all.contains { $0 > over && $0 < lock })
    #expect(all.contains(lock + 1800) && all.contains(lock + 6.75 * 3600), "\(all)")
  }

  /// Daytime locks come on the same day, before, in and after the hours that were chosen and the usual
  /// ones they replaced.
  @Test(arguments: [true, false]) func daytimeLocks(phoneOff: Bool) throws {
    let lived = try Lived.setUp()
    let starts: [TimeOfDay] = [.init(11, 30), .init(22, 15), .init(23, 30)]
    for from in starts {
      let lock = DaytimeLock(
        id: UUID(), name: "", weekdays: Set(1...7), from: from, to: from.adding(30))
      #expect(lived.send(.saveDaytime(lock))?.refusal == nil)
    }
    lived.use(to: try lived.date(8, 17))
    let chosen = Span(lock: try lived.date(8, 17, 40), unlock: try lived.date(8, 22))
    #expect(lived.send(.tonight(chosen))?.refusal == nil)
    if phoneOff { lived.skip(to: chosen.unlock) }
    let all = shut(lived, until: try lived.date(9, 12, 30)).filter { $0 > chosen.unlock }
    let expected = try [(8, 22), (8, 23), (9, 11)].flatMap { day, hour in
      let minutes = hour == 22 ? [15, 30] : [30, 45]
      return try minutes.map { try lived.date(day, hour, $0) }
    }
    #expect(all == expected)
  }

  /// Any week, with sleep at any hour, and any choice the lock takes: afterwards only the lock it's
  /// instead of is missing, and every other comes in full.
  @Test(arguments: 0..<60) func anyWeekAndAnyChoice(seed: Int) throws {
    var dice = Dice(seed: UInt64(seed) &+ 9000)
    let lived = try Lived.setUp()
    var usual = hours(.init(23), .init(7))
    for day in 1...7 {
      let lock = TimeOfDay(minutes: 15 * Int.random(in: 0..<96, using: &dice))
      let long = 15 * Int.random(in: 8...32, using: &dice)
      usual.byWeekday[day] =
        Int.random(in: 0..<6, using: &dice) == 0
        ? nil : .init(lock: lock, unlock: lock.adding(long))
    }
    lived.send(.setUsual(usual))
    lived.use(to: try lived.date(9, Int.random(in: 0..<24, using: &dice)))
    let calendar = lived.calendar
    let from = lived.now
    let nights = (7...14).map { Night.dec($0) }
    let locks = nights.compactMap { night in
      lived.book.usualSpan(night, in: calendar).map { LockBook.Due(night: night, span: $0) }
    }
    // Two that meet are a story of their own, and so is a choice made while one is on.
    let meets = zip(locks, locks.dropFirst()).contains { $1.span.lock < $0.span.unlock + 900 }
    guard !meets, !lived.isShut, !locks.contains(where: { $0.span.contains(from) }) else { return }
    let lock = from + 900 * Double(Int.random(in: 1...60, using: &dice))
    let chosen = Span(
      lock: lock, unlock: lock + 900 * Double(Int.random(in: 4...32, using: &dice)))
    guard lived.send(.tonight(chosen))?.refusal == nil else { return }
    let phoneOff = Bool.random(using: &dice)

    let met = locks.filter { $0.span.lock < chosen.unlock && chosen.lock < $0.span.unlock }
    let soon = locks.first {
      $0.span.lock > chosen.lock && $0.span.lock <= chosen.lock + 6 * 3600
    }
    let same = locks.first { $0.night == Night(containing: chosen.lock, in: calendar) }
    let gone = met.isEmpty ? [soon ?? same].compactMap { $0 } : met
    let others = locks.filter { !gone.contains($0) }.map(\.span)

    lived.now += 450
    lived.hear()
    if phoneOff, !others.contains(where: { $0.lock < chosen.unlock && from < $0.unlock }) {
      while lived.now < chosen.unlock { lived.now += 900 }
    }
    while lived.now < from + 3 * 86_400 {
      let now = lived.now
      let on = (others + [chosen]).contains { $0.contains(now) }
      #expect(lived.isShut == on, "\(seed) \(now): \(chosen), \(locks.map(\.span))")
      if lived.isShut != on { return }
      lived.use(to: now + 900)
    }
  }
}
