import Foundation
import Promises

extension Offers {
  static func weekly(_ moment: Moment) -> PlanOffer? {
    guard let review = Review(moment), silenced(review) == nil else { return nil }
    guard let change = candidates(review).first(where: { review.moment.allows($0) }),
      let next = Clock.date(
        day: review.night.adding(7, in: moment.calendar), at: .init(6), in: moment.calendar),
      moment.now < next
    else { return nil }
    return offer(change, for: review.night, ends: next)
  }

  /// Why this week's review offers nothing at all, or nil if it may.
  static func silenced(_ review: Review) -> HoldingStill? {
    let moment = review.moment
    let waits = moment.state.waits
    let night = review.night
    if moment.state.testRunning { return .testRunning }
    if moment.situation.contains(.away)
      || recent(moment.state.zoneChanged, within: Numbers.settling, of: night)
    {
      return .trip
    }
    if !moment.situation.intersection(silencing).isEmpty || moment.waitsForMonday {
      return .situation
    }
    if recent(waits.lockByHand, within: Numbers.handQuiet, of: night) { return .theyChoseByHand }
    if recent(waits.lastChange, within: Numbers.settling, of: night) || waits.answered == night {
      return .newChangeSettling
    }
    if waits.quietUntil.map({ night < $0 }) ?? false || moment.restsAfterSituation {
      return .newChangeSettling
    }
    if review.tooSoon { return .notEnoughNights }
    return nil
  }

  private static func waiting(_ change: String, _ review: Review) -> Bool {
    review.moment.state.waits.kept[change].map { review.night < $0 } ?? false
  }

  /// Every change that's ready, the first to offer first.
  static func candidates(_ review: Review) -> [PlanChange] {
    let moment = review.moment
    guard let week = moment.weeknight else { return [] }
    let verdict = review.check()
    var ready: [PlanChange] = []
    if verdict.failed, moment.state.moves.earlier > 0, !waiting("goBack", review) {
      let moves = moment.state.moves
      let before = moves.backTo ?? moves.baseLock ?? week.lock.adding(moves.earlier)
      if week.lock.minutes(to: before) > 0 { ready.append(.goBack(lock: before)) }
    }
    let latest = later(review, week)
    if let latest, !waiting("lockLater", review) { ready.append(.lockLater(latest)) }
    let gap = gapChange(review, week)
    if case .lockLater = gap, !waiting("lockLater", review), let gap { ready.append(gap) }
    if let pattern = weekday(review, week), !waiting("oneWeekday", review) {
      ready.append(pattern)
    }
    if let change = weekends(review, week), !waiting("weekends", review) { ready.append(change) }
    if !verdict.failed, !verdict.holding, case .lockSooner = gap,
      !waiting("lockSooner", review), let gap
    {
      ready.append(gap)
    }
    // Asleep long after the lock as it is, an earlier one would only be a longer wait.
    if latest == nil, !verdict.failed, !verdict.holding, earlierAllowed(review, week),
      !waiting("earlier", review)
    {
      ready.append(.earlier(lock: week.lock.adding(-Numbers.step)))
    }
    if let change = steadyMornings(review, week), !waiting("steadyMornings", review) {
      // Sometimes a steady morning comes before an earlier night.
      if morningFirst(moment.state.answers),
        let index = ready.firstIndex(where: { rank($0) == 7 })
      {
        ready.insert(change, at: index)
      } else {
        ready.append(change)
      }
    }
    return ready
  }

  /// Whether this person's sleep times may be spoken of or acted on.
  private static func mayUseSleep(_ moment: Moment) -> Bool {
    moment.measures && !moment.situation.contains(.troubleSleeping)
  }

  /// They fall asleep much later than when the lock was set, and the lock isn't moving earlier.
  private static func later(_ review: Review, _ week: UsualHours.Hours) -> TimeOfDay? {
    let moment = review.moment
    guard mayUseSleep(moment), moment.state.moves.steps == 0,
      let started = moment.state.started,
      Clock.nights(from: started, to: review.night) >= Numbers.shortWindow,
      Usual.last(Numbers.shortWindow, of: moment.nights, before: review.night).count
        >= Numbers.laterNeeds,
      let asleep = moment.asleep(over: Numbers.shortWindow)
    else { return nil }
    let reference =
      moment.state.moves.reference ?? week.lock.adding(Numbers.lockBeforeSleep)
    guard reference.minutes(to: asleep) >= Numbers.laterBy else { return nil }
    let before =
      moment.state.answers.easyStart == true
      ? Numbers.easyLockBeforeSleep : Numbers.lockBeforeSleep
    let move = week.lock.minutes(to: asleep.adding(-before))
    let step = Numbers.laterRounding
    let rounded = Int((Double(move) / Double(step)).rounded()) * step
    let lock = week.lock.adding(rounded)
    return rounded > 0 && !lock.isInDay ? lock : nil
  }

  private static func weekday(_ review: Review, _ week: UsualHours.Hours) -> PlanChange? {
    let moment = review.moment
    guard mayUseSleep(moment), let hours = moment.hours else { return nil }
    let recentNights = Usual.last(Numbers.window, of: moment.nights, before: review.night)
      .filter { !$0.weekend }
    for weekday in 1...5 where hours.byWeekday[weekday] == week {
      let same = recentNights.filter { $0.night.weekday(in: moment.calendar) == weekday }
        .suffix(Numbers.weekdayLast)
      let others = recentNights.filter { $0.night.weekday(in: moment.calendar) != weekday }
      guard same.count == Numbers.weekdayLast, others.count >= Numbers.checkNeeds else { continue }
      let usual = Clock.middle(others.map(\.asleep))
      let later = same.map { Clock.short(usual, Double($0.asleep.minutes)) }
      guard later.allSatisfy({ $0 >= Double(Numbers.weekdayLater) }) else { continue }
      let move = min(Numbers.weekdayMost, Int((Clock.median(later) / 5).rounded()) * 5)
      let lock = week.lock.adding(move)
      if !lock.isInDay { return .oneWeekday(weekday: weekday, lock: lock) }
    }
    return nil
  }

  private static func weekends(_ review: Review, _ week: UsualHours.Hours) -> PlanChange? {
    let moment = review.moment
    guard mayUseSleep(moment), !moment.state.waits.askedWeekend, moment.weekendHours == nil,
      !moment.state.answers.keepsUp.contains(.scheduleChanges),
      let started = moment.state.started,
      Clock.nights(from: started, to: review.night) >= Numbers.weekendOfferAfter,
      let usual = moment.usual.week, let weekend = moment.usual.weekend
    else { return nil }
    let later = Usual.weekendLater(week: usual, weekend: weekend)
    // The question is about a later lock, so a weekend that only wakes later isn't one.
    guard later.lock > 0 else { return nil }
    return .weekends(
      lock: week.lock.adding(later.lock), unlock: week.unlock.adding(later.wake))
  }

  /// For someone who isn't sleepy until late, or who asked for steadier sleep.
  static func morningFirst(_ answers: Answers) -> Bool {
    answers.keepsUp.contains(.notSleepyYet) || answers.wantsMore == false
  }

  /// Every condition for a step earlier. Each one that fails leaves it out.
  private static func earlierAllowed(_ review: Review, _ week: UsualHours.Hours) -> Bool {
    let moment = review.moment
    let answers = moment.state.answers
    let moves = moment.state.moves
    let lock = week.lock.adding(-Numbers.step)
    guard moment.mayLockEarlier, answers.enough != true,
      // Without a usual time there'd be nothing to check the step against.
      moment.times != nil, !moves.wentBack, review.goodWeek(before: review.night),
      !lock.isInDay, lock.forward(to: week.unlock) <= Numbers.longestLock
    else { return false }
    // Someone who eased in is asked for the usual half hour after a good week.
    if easing(moment, week) { return true }
    guard moves.earlier + Numbers.step <= Numbers.mostEarlier, let sleep = moment.sleepMinutes
    else { return false }
    let stop = moves.steps == 0 ? Numbers.shortSleep : Numbers.enoughSleep
    return sleep < stop || answers.wantsMore == true
  }

  static func easing(_ moment: Moment, _ week: UsualHours.Hours) -> Bool {
    guard moment.state.answers.easyStart == true, moment.state.moves.steps == 0,
      let asleep = moment.times?.asleep
    else { return false }
    return week.lock == asleep.adding(-Numbers.easyLockBeforeSleep)
  }

  private static func steadyMornings(_ review: Review, _ week: UsualHours.Hours) -> PlanChange? {
    let moment = review.moment
    let answers = moment.state.answers
    let late = answers.keepsUp.contains(.notSleepyYet)
    // Nobody short of sleep is asked to give up their weekend sleep, unless late nights are why.
    guard !moment.state.waits.steadyMornings, !answers.keepsUp.contains(.scheduleChanges),
      (moment.sleepMinutes ?? 0) >= Numbers.shortSleep || (late && moment.wakesWithinAnHour),
      !recent(moment.state.waits.wakeByHand, within: Numbers.handQuiet, of: review.night),
      let times = moment.times, morningsVary(moment, times)
    else { return nil }
    let weekendWake = week.unlock.adding(Numbers.steadyMorningsSpread)
    if moment.weekendHours?.unlock == weekendWake { return nil }
    return .steadyMornings(wake: week.unlock, weekendWake: weekendWake)
  }

  static func morningsVary(_ moment: Moment, _ times: Usual.Times) -> Bool {
    if let weekend = moment.weekendTimes,
      abs(times.awake.minutes(to: weekend.awake)) > Numbers.steadyMorningsSpread
    {
      return true
    }
    let wakes = Usual.last(Numbers.window, of: moment.nights, before: moment.night).map(\.wake)
    return wakes.count >= Numbers.nightsNeeded
      && Clock.halfSpread(wakes) > Numbers.steadyMorningsSpread
  }
}

extension Moment {
  /// A weekend wake-up within an hour of the weekday one, so a steady one takes almost no sleep.
  var wakesWithinAnHour: Bool {
    guard let week = times, let weekend = weekendTimes else { return true }
    return abs(week.awake.minutes(to: weekend.awake)) <= Numbers.steadyMorningsSpread
  }
}
