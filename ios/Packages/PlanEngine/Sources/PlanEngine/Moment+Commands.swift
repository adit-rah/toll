import Foundation
import Promises

extension UsualHours {
  /// Every night's lock, moved by the same amount.
  func shifted(by minutes: Int) -> UsualHours {
    var out = self
    for (day, held) in byWeekday { out.byWeekday[day]?.lock = held.lock.adding(minutes) }
    for (day, _) in byWeekday { out.byWeekday[day]?.byHand = false }
    return out
  }
}

extension Moment {
  /// What a yes asks of the lock.
  func commands(for change: PlanChange) -> [LockCommand] {
    switch change {
    // Not "lock later": that one is for a tap, and stops an hour after the usual time.
    case .lateEvent(let lock):
      guard let usual = Offers.usualSpan(night, self) else { return [] }
      return [.tonight(Span(lock: lock, unlock: usual.unlock))]
    case .earlyStart(let span): return [.tonight(span)]
    case .clocksChange:
      return clockStepTonight(agreeing: true).map { [.tonight($0)] } ?? []
    case .goBack(let lock), .lockLater(let lock), .lockSooner(let lock),
      .earlier(let lock):
      guard let hours, let week = weeknight else { return [] }
      return [.setUsual(hours.shifted(by: week.lock.minutes(to: lock)))]
    case .oneWeekday(let weekday, let lock):
      guard var hours else { return [] }
      hours.byWeekday[weekday]?.lock = lock
      return [.setUsual(hours)]
    case .weekends(let lock, let unlock):
      guard var hours else { return [] }
      for day in [6, 7] where hours.byWeekday[day] != nil {
        hours.byWeekday[day] = .init(lock: lock, unlock: unlock)
      }
      return [.setUsual(hours)]
    case .steadyMornings(let wake, let weekendWake):
      guard var hours else { return [] }
      for (day, _) in hours.byWeekday {
        hours.byWeekday[day]?.unlock = day >= 6 ? weekendWake : wake
      }
      return [.setUsual(hours)]
    }
  }

  private var saturday: Night {
    night.adding(7 - night.weekday(in: calendar), in: calendar)
  }

  func clockStepTonight(agreeing: Bool = false) -> Span? {
    let saturday = saturday
    let agreed =
      agreeing
      ? State.ClockSteps(night: saturday, minutes: Offers.jump(during: saturday, in: calendar))
      : state.clocks
    let step = agreed.map { Offers.agreedStep(night, $0, in: calendar) } ?? 0
    guard step > 0, state.tonight?.night != night,
      situation.intersection(Offers.silencing).isEmpty,
      let usual = Offers.usualSpan(night, self), now < usual.lock
    else { return nil }
    let lock = usual.lock.addingTimeInterval(Double(-step * 60))
    return lock > now ? Span(lock: lock, unlock: usual.unlock) : nil
  }

  /// What an answer to an offer leaves behind.
  mutating func settle(_ offer: PlanOffer, yes: Bool) {
    let change = offer.change
    let times = times(of: change)
    let weekdayOnly: Bool =
      switch change {
      case .oneWeekday, .weekends: true
      default: false
      }
    note(
      yes ? .changed(change) : .kept(change), before: times.before,
      after: yes ? times.after : times.before,
      why: yes ? (weekdayOnly ? .sleepsLater : .saidYes) : .saidKeep)
    if change.isTonightOnly {
      if !yes {
        if case .clocksChange = change {
          state.waits.declined[change.name] = saturday
        } else {
          state.waits.declined[change.name] = night
          if case .lateEvent(let lock) = change {
            let before = state.waits.lateNo.flatMap { $0.night == night ? $0.times : nil } ?? 0
            state.waits.lateNo = .init(night: night, lock: lock, times: before + 1)
          }
        }
      } else if case .clocksChange = change {
        state.clocks = .init(night: saturday, minutes: Offers.jump(during: saturday, in: calendar))
      } else {
        state.tonight = .init(night: night, change: change)
        if case .earlyStart(let span) = change {
          let wake = TimeOfDay(of: span.unlock, in: calendar)
          state.earlyWake = .init(night: night, time: wake, agreed: now)
        }
      }
      return
    }
    guard let review = Review(self) else { return }
    // Asked once: a yes or a no to the gap's time is the last of it.
    if let week = weeknight, Offers.gapChange(review, week) == change {
      state.waits.declined[Offers.gapAsked] = review.night
    }
    let later = review.night.adding(Numbers.keepWaits, in: calendar)
    state.waits.answered = review.night
    if case .weekends = change { state.waits.askedWeekend = true }
    guard yes else {
      state.waits.kept[change.name] = later
      if case .goBack = change {
        // Keeping the earlier lock ends the moving, and they're trusted on it.
        state.moves.wentBack = true
        state.moves.holdUntil = nil
      }
      return
    }
    state.waits.lastChange = review.night
    switch change {
    case .earlier:
      if let week = weeknight, Offers.easing(self, week) {
        state.answers.easyStart = false
      } else {
        if state.moves.steps == 0 {
          state.moves.baseAsleep = asleep(over: Numbers.window)
          state.moves.baseLock = weeknight?.lock
          state.moves.backTo = state.moves.backTo ?? weeknight?.lock
        }
        state.moves.steps += 1
        state.moves.earlier += Numbers.step
      }
    case .goBack:
      state.moves.earlier = 0
      state.moves.forgetBaseline()
      state.moves.wentBack = true
      state.waits.quiet(until: later)
    case .lockLater(let lock):
      let moved = weeknight.map { $0.lock.minutes(to: lock) } ?? 0
      state.moves.earlier = max(0, state.moves.earlier - moved)
      state.moves.forgetBaseline()
      state.moves.reference = asleep(over: Numbers.shortWindow)
      state.waits.quiet(until: later)
    case .lockSooner:
      // What they were expected to fall asleep at stays, or the new lock would read as a later sleep.
      state.moves.reference =
        state.moves.reference ?? weeknight?.lock.adding(Numbers.lockBeforeSleep)
      state.waits.quiet(until: later)
    case .steadyMornings: state.waits.steadyMornings = true
    case .oneWeekday, .weekends, .earlyStart, .lateEvent, .clocksChange: break
    }
  }

  mutating func change(_ kind: PlanLineKind, removed: Bool) {
    let before = time(of: kind)
    if removed {
      state.removed.insert(kind)
      state.added.remove(kind)
      state.own[kind.rawValue] = nil
      // Taking the alarm out is the one thing that undoes a yes to waking early.
      if kind == .alarm { state.earlyWake = nil }
    } else {
      state.removed.remove(kind)
      state.added.insert(kind)
    }
    note(
      removed ? .removed(kind) : .added(kind), before: before, after: time(of: kind),
      why: .theyChose)
  }

  mutating func setByHand(_ kind: PlanLineKind, _ time: TimeOfDay, ends: TimeOfDay?) -> PlanAnswer {
    if let week = weeknight ?? proposed?.byWeekday[1], isAfterLock(kind, time, ends, week) {
      return .needsANewTime(kind)
    }
    let before = self.time(of: kind)
    state.own[kind.rawValue] = Own(time: time, ends: ends)
    state.removed.remove(kind)
    state.added.insert(kind)
    note(.byHand(kind, time), before: before, after: time, why: .theyChose)
    return .done
  }

  /// An evening line that would land while apps are locked.
  private func isAfterLock(
    _ kind: PlanLineKind, _ time: TimeOfDay, _ ends: TimeOfDay?, _ hours: UsualHours.Hours
  ) -> Bool {
    guard ![.alarm, .goOutside, .lock, .unlock].contains(kind) else { return false }
    let locked = hours.lock.forward(to: hours.unlock)
    let starts = hours.lock.forward(to: time)
    let endsAt = ends.map { hours.lock.forward(to: $0) } ?? 0
    return (starts > 0 && starts < locked) || (endsAt > 0 && endsAt < locked)
  }

  /// A line set by hand that the lock has since moved in front of.
  func lineAfterLock() -> PlanLineKind? {
    guard let week = weeknight else { return nil }
    return PlanLineKind.allCases.first { kind in
      state.own[kind.rawValue].map { isAfterLock(kind, $0.time, $0.ends, week) } ?? false
    }
  }

  mutating func set(_ situation: Situation, _ on: Bool) {
    var answered = false
    if situation.contains(.justTheLock) {
      state.answers.justTheLock = on
      state.unsure.remove(.justTheLock)
      answered = true
    }
    if situation.contains(.healthCaution) {
      // Taking it off never answers a health check nobody was asked.
      if on || state.answers.health == true {
        state.answers.health = on
        state.unsure.remove(.health)
      }
      answered = true
    }
    if situation.contains(.troubleSleeping) {
      if on {
        state.answers.keepsUp.insert(.troubleSleeping)
      } else {
        state.answers.keepsUp.remove(.troubleSleeping)
        state.answers.troubleOften = false
      }
      state.unsure.subtract([.keepsUp, .troubleOften])
      answered = true
    }
    let dated = situation.subtracting([
      .justTheLock, .healthCaution, .troubleSleeping, .veryShortNight,
    ])
    if !dated.isEmpty {
      state.unsure.remove(.situations)
      let open = state.situations.firstIndex { $0.raw == dated.rawValue && $0.to == nil }
      if on, open == nil {
        state.situations.append(.init(raw: dated.rawValue, from: night, to: nil))
      } else if !on, let open {
        state.situations[open].to = night
        // The old plan comes back, and nothing is suggested for a week.
        state.waits.quiet(until: night.adding(Numbers.afterSituation, in: calendar))
      } else {
        return
      }
    } else if !answered {
      return
    }
    note(.situation(situation, on))
  }

  mutating func restored(justTheLock: Bool?) {
    // A plan that has heard anything is this phone's own, and knows better.
    guard state.answers == State().answers, state.unsure.isEmpty
    else { return }
    state.answers.justTheLock = justTheLock
    // Only what there's a way to say again, or nothing would ever be offered.
    state.unsure.formUnion([.health, .keepsUp])
  }

  mutating func hear(_ question: PlanQuestion, _ values: [String]) {
    let value = values.first
    let yes = value.flatMap { ["yes": true, "no": false][$0] }
    if let known = Unsure(answeredBy: question) { state.unsure.remove(known) }
    switch question {
    case .keepsUp: state.answers.keepsUp = Set(values.compactMap(KeepsUp.init(rawValue:)))
    case .troubleHowOften: state.answers.troubleOften = value == "often"
    case .justTheLock: state.answers.justTheLock = yes
    case .health: state.answers.health = HealthAnswer(told: values) == .careful
    case .healthSigns: hearSigns(values)
    case .under18: state.answers.under18 = yes
    case .coffee: state.answers.coffee = value.flatMap(Coffee.init(rawValue:))
    case .wakes: state.answers.alarm = value.map { $0 == "alarm" }
    case .outside: state.answers.outside = yes
    case .bedTime:
      state.answers.bedTime = value.flatMap(Int.init).map { TimeOfDay(minutes: $0) }
    case .lieAwake: state.answers.lieAwake = yes
    case .sleepsInDay: state.answers.sleepsInDay = yes
    case .easyStart: state.answers.easyStart = yes
    case .wantsMore: state.answers.wantsMore = yes
    case .enough: state.answers.enough = yes
    case .sooner:
      if let value { state.moves.sooner = .init(steps: state.moves.steps, answer: value) }
      // Lying awake longer is the same report, whichever way it was asked.
      if value == "longer" { heardAwake(true) }
    case .awakeLonger: if let yes { heardAwake(yes) }
    case .afternoons: state.answers.saidAfternoons = true
    case .reviewed: state.waits.reviewed = Review.sunday(at: now, in: calendar)
    case .helping, .keptEightWeeks:
      if value == "monthly" { state.answers.monthlyReviews = true }
      if value == "weekly" { state.answers.monthlyReviews = false }
      state.waits.helping = Review.sunday(at: now, in: calendar)
    case .asFarAsItGoes:
      state.answers.enough = true
      state.moves.saidAsFar = true
    case .notWorking:
      // Awake a lot at night: their sleep is left alone.
      if value == "awake" { state.answers.keepsUp.insert(.troubleSleeping) }
    case .test:
      state.testRunning = value == "on"
      // "open" is a test the plan may change under: its days are followed and nothing stands still.
      let hasDays = value == "on" || value == "open"
      state.testHides = hasDays ? TestDays.hides(values.dropFirst()) : nil
      state.testTimes = hasDays ? TestDays.times(values.dropFirst()) : nil
    case .unlockedOften: state.waits.unlockedAsked = Review.sunday(at: now, in: calendar)
    case .start, .times, .mornings: break
    }
  }

  /// Signs lead to a doctor and the driving warning. They never answer the health check.
  private mutating func hearSigns(_ values: [String]) {
    if values.contains(HealthSign.sleepyByDay.rawValue) {
      state.answers.sleepyByDay = true
    } else if state.answers.sleepyByDay != nil {
      state.answers.sleepyByDay = false
    }
  }
}

extension PlanChange {
  /// What a "keep" is remembered by.
  var name: String {
    switch self {
    case .earlyStart: "earlyStart"
    case .lateEvent: "lateEvent"
    case .clocksChange: "clocksChange"
    case .goBack: "goBack"
    case .lockLater: "lockLater"
    case .lockSooner: "lockSooner"
    case .oneWeekday: "oneWeekday"
    case .weekends: "weekends"
    case .earlier: "earlier"
    case .steadyMornings: "steadyMornings"
    }
  }
}
