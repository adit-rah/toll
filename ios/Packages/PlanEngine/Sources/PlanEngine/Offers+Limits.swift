import Foundation
import Promises

extension Moment {
  /// The one check every offer passes. A yes must change something and never lock more than 6 hours
  /// before the usual time or for over 14. A change that lasts never leaves less time locked than they
  /// usually sleep (7 hours, if they sleep less), unless the night was already that short.
  func allows(_ change: PlanChange) -> Bool {
    guard situation.intersection(Offers.silencing).isEmpty else { return false }
    if locksEarlier(change), !mayLockEarlier || !healthClear { return false }
    switch change {
    case .earlyStart(let span): return allows(tonight: span)
    case .lateEvent(let lock):
      guard let usual = Offers.usualSpan(night, self) else { return false }
      // The event happens whether or not the lock moves, and it's for this night alone.
      return allows(tonight: Span(lock: lock, unlock: usual.unlock), mayShorten: true)
    case .clocksChange: return clockStepsFit
    default:
      guard let old = hours, case .setUsual(let new) = commands(for: change).first else {
        return false
      }
      // The lock keeps 3 different sets of times at most.
      let patterns = Set(new.byWeekday.values.map { [$0.lock.minutes, $0.unlock.minutes] })
      var changes = false
      let fits = new.byWeekday.allSatisfy { day, held in
        guard let was = old.byWeekday[day] else { return false }
        if held.lock == was.lock, held.unlock == was.unlock { return true }
        changes = true
        let length = held.lock.forward(to: held.unlock)
        // Going back only returns them to the night they had before the plan moved it.
        let enough =
          change.name == "goBack" || length >= floor(weekday: day)
          || length >= was.lock.forward(to: was.unlock)
        return enough && length <= Numbers.longestLock
          && held.lock.minutes(to: was.lock) <= Numbers.mostBeforeUsual
      }
      return fits && changes && patterns.count <= Numbers.patterns
    }
  }

  /// Whether anything may lock earlier for them now. Asked when it's offered, and again each time
  /// something already agreed would be sent.
  var mayLockEarlier: Bool {
    let answers = state.answers
    if answers.awakeStops == nil { return true }
    return situation.intersection(Offers.silencing.union(.troubleSleeping)).isEmpty
      && answers.awakeStops != true && !saidAwakeLately
      && answers.lieAwake != true && answers.sleepsInDay != true
      && !AnswerRules.ruledOut(answers.keepsUp, lieAwake: answers.lieAwake).contains(.earlierNights)
  }

  /// One yes holds earlier nights back until they say no. No time ends it, since someone whose
  /// reviews come once a month may not be asked again for weeks.
  var saidAwakeLately: Bool {
    state.waits.awake?.last?.yes == true || state.unsure.contains(.awake)
  }

  private var healthClear: Bool { state.answers.healthAnswer.mayOfferEarlierNapOrTest }

  func locksEarlier(_ change: PlanChange) -> Bool {
    switch change {
    case .earlyStart, .clocksChange, .earlier: return true
    case .lateEvent: return false
    default:
      guard let old = hours, case .setUsual(let new) = commands(for: change).first else {
        return false
      }
      return new.byWeekday.contains { day, held in
        old.byWeekday[day].map { held.lock.minutes(to: $0.lock) > 0 } ?? false
      }
    }
  }

  /// Whether the health question is all that stands between them and an earlier lock.
  var waitsOnHealth: Bool {
    guard state.answers.health == nil else { return false }
    var answered = self
    answered.state.answers.health = false
    return Offers.now(answered).map { locksEarlier($0.change) } ?? false
  }

  private func floor(weekday: Int) -> Int {
    let usual = [6, 7].contains(weekday) ? weekendTimes ?? times : times
    return max(Numbers.enoughLocked, usual.map { $0.asleep.forward(to: $0.awake) } ?? 0)
  }

  private func allows(tonight span: Span, mayShorten: Bool = false) -> Bool {
    guard let usual = Offers.usualSpan(night, self), span != usual else { return false }
    let enough = mayShorten || span.minutes >= usual.minutes
    return enough && span.minutes <= Numbers.longestLock
      && usual.lock.timeIntervalSince(span.lock) <= Double(Numbers.mostBeforeUsual * 60)
  }

  /// Every night on the way to the clocks changing stays within 14 hours.
  private var clockStepsFit: Bool {
    let saturday = night.adding(7 - night.weekday(in: calendar), in: calendar)
    let minutes = Offers.jump(during: saturday, in: calendar)
    return (0..<Offers.clockNights(minutes)).allSatisfy { before in
      let step = saturday.adding(-before, in: calendar)
      guard let usual = Offers.usualSpan(step, self) else { return true }
      return usual.minutes + Offers.clockStep(step, saturday: saturday, minutes: minutes)
        <= Numbers.longestLock
    }
  }
}
