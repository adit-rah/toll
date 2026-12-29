import Foundation
import Promises

/// How long this person takes from the lock to falling asleep, and the one new lock time offered when
/// that isn't what the lock was set for.
extension Offers {
  /// The middle of their nights, if it can be trusted. A night counts when it ran as planned: locked
  /// on time, nothing unlocked, and nothing different about it, with a measured time of falling asleep.
  ///
  /// Nights vary, so it takes 4 weeks of them, a spread that pins the middle to within 9 minutes, and
  /// a difference from the assumed gap of 3.5 times that error. Simulated over a year of weekly looks,
  /// someone with no real difference is offered a new time 4 times in 100 at most.
  static func gap(_ moment: Moment, before night: Night, assumed: Int) -> Int? {
    let slept = Dictionary(
      moment.nights.filter { $0.from == .sleep && $0.night < night }.map { ($0.night, $0.day) },
      uniquingKeysWith: { first, _ in first })
    let gaps: [Double] = moment.records.compactMap { record in
      guard record.start == .onTime || record.start == .firstUse, record.unlocks == 0,
        record.urgent == 0, let lock = record.planned?.lock, let day = slept[record.night]
      else { return nil }
      return day.asleep.timeIntervalSince(lock) / 60
    }
    guard gaps.count >= Numbers.gapNights else { return nil }
    let middle = Clock.median(gaps)
    let spread = 1.4826 * Clock.median(gaps.map { abs($0 - middle) })
    let error = 1.2533 * spread / Double(gaps.count).squareRoot()
    let off = abs(middle - Double(assumed))
    guard error <= Numbers.gapError, off >= Double(Numbers.gapOff),
      off >= Numbers.gapErrors * error
    else { return nil }
    return Int(middle.rounded())
  }

  /// Later for someone asleep soon after the lock, sooner for someone who takes longer. Asked once
  /// ever, and never of someone whose sleep the plan is already moving.
  static func gapChange(_ review: Review, _ week: UsualHours.Hours) -> PlanChange? {
    let moment = review.moment
    let answers = moment.state.answers
    let assumed =
      answers.easyStart == true ? Numbers.easyLockBeforeSleep : Numbers.lockBeforeSleep
    guard moment.measures, !moment.situation.contains(.troubleSleeping),
      moment.state.moves.steps == 0, moment.state.waits.declined[gapAsked] == nil,
      let real = gap(moment, before: review.night, assumed: assumed)
    else { return nil }
    let move = Int((Double(assumed - real) / Double(Numbers.gapRounding)).rounded())
    let lock = week.lock.adding(move * Numbers.gapRounding)
    guard !lock.isInDay else { return nil }
    if move > 0 { return .lockLater(lock) }
    // Falling asleep much later than the lock was set for has its own question, the other way round.
    let reference =
      moment.state.moves.reference ?? week.lock.adding(Numbers.lockBeforeSleep)
    let late =
      moment.asleep(over: Numbers.shortWindow).map {
        reference.minutes(to: $0) >= Numbers.laterBy
      } ?? false
    guard !late, !moment.state.moves.wentBack, answers.enough != true else { return nil }
    return .lockSooner(lock)
  }

  static let gapAsked = "gap"
}
