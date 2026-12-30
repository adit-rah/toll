import Foundation
import Promises

extension Moment {
  var shownHours: UsualHours? { hours ?? proposed }

  func lineInput(_ hours: UsualHours.Hours, weekend: Bool) -> LineInput {
    let times = weekend ? weekendTimes ?? self.times : self.times
    var awake = times?.awake
    // Waking by their sleep times, a weekend is still held to the plan's own rule.
    if state.lockTimes != nil, weekend, let week = self.times, let end = weekendTimes {
      awake = week.awake.adding(Usual.weekendLater(week: week, weekend: end).wake)
    }
    return LineInput(
      lock: hours.lock, unlock: hours.unlock, lockByHand: hours.byHand, asleep: times?.asleep,
      awake: awake, answers: state.answers, situation: situation, own: state.ownLines,
      removed: state.removed, added: state.added, typed: state.typed != nil,
      steps: state.typed == nil && usual.from == .steps,
      chosen: state.lockTimes != nil)
  }

  func plan() -> Plan? {
    guard let hours = shownHours,
      let week = weeknight ?? hours.byWeekday[1]
        ?? hours.byWeekday.min(by: { $0.key < $1.key })?
        .value
    else { return nil }
    let day = Lines.day(lineInput(week, weekend: false))
    let friday = hours.byWeekday[6] ?? hours.byWeekday[7]
    let weekend: [PlanLine]? = friday.flatMap { friday in
      let lines = Lines.day(lineInput(friday, weekend: true)).lines
      // The same lock every night can still have a later wake-up at the weekend.
      return friday == week && lines.map(\.time) == day.lines.map(\.time) ? nil : lines
    }
    return Plan(
      lines: day.lines, leftOut: day.leftOut, from: from, weekend: weekend,
      heldWeekend: heldWeekend)
  }

  private var heldWeekend: Bool {
    guard let typed = state.typed, let weekend = typed.weekend else { return false }
    return Usual.holds(week: typed.week, weekend: weekend)
  }

  private var from: TimesFrom {
    if state.typed != nil || usual.week == nil { return .typed }
    return usual.from == .sleep ? .sleep(nights: usual.nights) : .steps(days: usual.nights)
  }

  /// This night's lines as real moments. When tonight's lock isn't the usual one, the evening moves
  /// with it and the morning with the unlock. A line set by hand stays put.
  func tonight(_ night: Night, span: Span?) -> Tonight? {
    guard let all = shownHours, let usual = all.byWeekday[night.weekday(in: calendar)],
      let plain = night.span(lock: usual.lock, unlock: usual.unlock, in: calendar)
    else { return nil }
    var lock = plain.lock
    var unlock = plain.unlock
    let step = state.clocks.map { Offers.agreedStep(night, $0, in: calendar) } ?? 0
    lock = lock.addingTimeInterval(Double(-step * 60))
    let stepped = lock
    var change = state.tonight.flatMap { $0.night == night ? $0.change : nil }
    // They said yes to it, so its morning holds even if the lock is then skipped.
    if case .earlyStart(let agreed) = change { (lock, unlock) = (agreed.lock, agreed.unlock) }
    if let span, Night(containing: span.lock, in: calendar) == night {
      lock = span.lock
      unlock = span.unlock
    }
    if change == nil, step > 0, lock == stepped { change = .clocksChange(lock: lock) }
    let movedEvening = lock != plain.lock
    let weekend = night.isWeekend(in: calendar)
    var input = lineInput(usual, weekend: weekend)
    input.lock = TimeOfDay(of: lock, in: calendar)
    input.unlock = TimeOfDay(of: unlock, in: calendar)
    input.latest = state.earlyWake.flatMap { $0.night == night ? $0.time : nil }
    let usualInput = lineInput(usual, weekend: weekend)
    let hidden = TestDays.hidden(on: night, in: state)
    let lines = Lines.day(input).lines.compactMap { line -> Tonight.Moment? in
      if hidden.contains(line.kind) { return nil }
      let morning = [.unlock, .alarm, .goOutside].contains(line.kind)
      var line = line
      if line.kind == .tomorrowsTasks, isBeforeTheBigDay(night), let usualTime = line.time {
        line = PlanLine(
          .tomorrowsTasks, at: usualTime.adding(-Numbers.bigTasksEarlier), reason: .tonightOnly)
      }
      // An alarm set by hand moves only when an early start would have it ring too late.
      if let latest = input.latest, line.kind == .alarm, line.byHand,
        let own = line.time, latest.minutes(to: own) > 0
      {
        line = PlanLine(.alarm, at: latest, reason: .tonightOnly)
      }
      // The reason a line has tonight: only what actually moved says so.
      if !line.byHand {
        let same = Lines.day(usualInput).lines.first { $0.kind == line.kind }
        if morning ? same?.time != line.time : movedEvening || line.reason == .tonightOnly {
          line = PlanLine(line.kind, at: line.time, ends: line.ends, reason: .tonightOnly)
        } else if let same {
          line = same
        }
      }
      if let time = TestDays.time(of: line.kind, on: night, in: state) {
        line = PlanLine(line.kind, at: time, reason: .tonightOnly)
      }
      let at: Date?
      let time = line.time ?? input.wake.adding(Numbers.outsideAfterWaking)
      switch line.kind {
      case .lock: at = lock
      case .unlock: at = unlock
      // The one that goes with this morning, a little before the unlock or after it.
      case .alarm, .goOutside:
        at = Clock.date(time, after: unlock.addingTimeInterval(-12 * 3600), in: calendar)
      default:
        // One they set that the lock has since moved in front of stays that evening, rather than
        // going to the evening before.
        let passed =
          line.byHand
          && lock < unlock
          && night.date(at: time, in: calendar).map { $0 > lock && $0 < unlock } == true
        at =
          passed ? night.date(at: time, in: calendar) : Clock.date(time, before: lock, in: calendar)
      }
      guard let at else { return nil }
      let ends = line.ends.flatMap { Clock.date($0, after: at, in: calendar) }
      return .init(line, at: at, ends: ends)
    }
    return Tonight(night: night, lines: lines.sorted { $0.at < $1.at }, change: change)
  }

  func holdingStill() -> HoldingStill? {
    guard Offers.now(self) == nil else { return nil }
    if state.testRunning { return .testRunning }
    if times == nil, hours == nil { return .notEnoughNights }
    if let review = Review(self) {
      let silenced = Offers.silenced(review)
      if let silenced, silenced != .notEnoughNights { return silenced }
      if state.moves.wentBack { return .wentBack }
      if state.moves.earlier >= Numbers.mostEarlier { return .asFarAsItGoes }
      return silenced ?? .nothingToChange
    }
    if !situation.intersection(Offers.silencing).isEmpty { return .situation }
    return .notEnoughNights
  }

  func facts() -> Facts {
    var facts = Facts()
    let typed = state.typed != nil
    // Someone with trouble sleeping is never shown a sleep time, and nobody is on just the lock.
    let hidden = !situation.intersection([.troubleSleeping, .justTheLock, .healthCaution, .newBaby])
      .isEmpty
    let source: Source = typed ? .told : .measured(nights: usual.nights)
    let window = Usual.last(Numbers.window, of: nights, before: night)
    let week = window.filter { !$0.weekend }
    let ends = window.filter(\.weekend)
    func put(_ key: FactKey<TimeOfDay>, _ value: TimeOfDay?, _ times: [TimeOfDay]) {
      facts[key] = Fact(
        value, within: value == nil || typed ? nil : Clock.within(times), source: source,
        asOf: now)
    }
    put(.asleep, hidden ? nil : times?.asleep, week.map(\.asleep))
    put(.asleepWeekend, hidden ? nil : weekendTimes?.asleep, ends.map(\.asleep))
    put(.awake, hidden ? nil : times?.awake, week.map(\.wake))
    put(.awakeWeekend, hidden ? nil : weekendTimes?.awake, ends.map(\.wake))
    facts[.sleepSettled] = Fact(hidden ? nil : settled, source: source, asOf: now)
    lastNight(&facts, hidden: hidden)
    if !hidden && !typed && !window.isEmpty {
      facts[.foundNights] = Fact(
        window.map { FoundNight(asleep: $0.asleep, awake: $0.wake) }, source: source, asOf: now)
    }
    facts[.healthAnswer] = Fact(
      careful ? .careful : state.answers.healthAnswer, source: .told, asOf: now)
    facts[.recentWakeUps] = wakeUps(hidden: hidden)
    sleepFacts(&facts)
    weeklyFacts(&facts)
    facts[.planAsks] = Fact(questions(), source: .told, asOf: now)
    if state.tonight?.night == night
      || ["earlyStart", "lateEvent"].contains(where: { state.waits.declined[$0] == night })
    {
      facts[.answeredTonight] = Fact(true, source: .told, asOf: now)
    }
    facts[.plannedWakes] = plannedWakes()
    facts[.lastZoneChange] = state.zoneChanged.map { Fact($0, source: .told, asOf: now) }
    differentFacts(&facts)
    // Never hidden: the driving warning is for exactly this.
    facts[.fallsAsleepInDay] = state.answers.sleepyByDay.map {
      Fact($0, source: .told, asOf: now)
    }
    return facts
  }

  private func weeklyFacts(_ facts: inout Facts) {
    let stopped: Bool? =
      state.answers.awakeStops == true ? true : saidAwakeLately ? false : nil
    facts[.earlierStopped] = stopped.map { Fact($0, source: .told, asOf: now) }
    if let week = times {
      facts[.weeknightSleepMinutes] = Fact(
        week.asleep.forward(to: week.awake), source: .told, asOf: now)
      if let weekend = weekendTimes {
        let later: Int = week.awake.minutes(to: weekend.awake)
        facts[.weekendLaterMinutes] = Fact(later, source: .told, asOf: now)
      }
    }
    let month = checkNights(Numbers.window)
    if month.count >= Numbers.fourWeeksNeeds {
      facts[.sleptSevenForFourWeeks] = Fact(
        Clock.median(month.map { Double($0.minutes) }) >= Double(Numbers.shortSleep),
        source: .measured(nights: month.count), asOf: now)
    }
    facts[.wantsMoreSleep] = state.answers.wantsMore.map {
      Fact($0, source: .told, asOf: now)
    }
    reviewFacts(&facts)
    lookingBackFacts(&facts)
    if state.moves.earlier > 0 {
      facts[.lockMoved] = Fact(
        LockMoved(minutes: state.moves.earlier, weeks: weeksSinceFirstStep), source: .told,
        asOf: now)
    }
  }

  private func lookingBackFacts(_ facts: inout Facts) {
    if let started = state.started {
      let gone = Clock.nights(from: started, to: night)
      let unwell = situation.intersection([.ill, .newBaby])
      let due = gone >= Numbers.window && state.answers.saidAfternoons != true && unwell.isEmpty
      facts[.asksAfternoons] = Fact(due, source: .told, asOf: now)
      let long = state.long
      let ago = long?.began.map { Clock.nights(from: $0, to: night) } ?? gone
      if ago < Numbers.longDays + Numbers.longShown, state.typed == nil,
        situation.intersection(Lines.noSleepTimes).isEmpty
      {
        facts[.twelveWeeks] = state.long?.found.map { Fact($0, source: .told, asOf: now) }
      }
    }
    let ill = state.nights(with: .ill, from: night.adding(-62, in: calendar), to: night, calendar)
    if !ill.isEmpty { facts[.illNights] = Fact(ill, source: .told, asOf: now) }
  }

  private func reviewFacts(_ facts: inout Facts) {
    let last = state.waits.reviewed
    facts[.lastReview] = last.map { Fact($0, source: .told, asOf: now) }
    facts[.reviewsMonthly] = state.answers.monthlyReviews.map {
      Fact($0, source: .told, asOf: now)
    }
    guard let review = Review.sunday(at: now, in: calendar) else { return }
    let skipped = Reviews.skipped(
      last: last, records: records, review: review, calendar: calendar)
    let due = Reviews.isDue(
      review: review, last: last, skipped: skipped,
      choseMonthly: state.answers.monthlyReviews == true)
    facts[.reviewDue] = Fact(due, source: .told, asOf: now)
  }

  /// Weeks since the first earlier step that still stands, at least 1.
  var weeksSinceFirstStep: Int {
    let steps = state.history.reversed().prefix { event in
      if case .changed(.goBack) = event.what { return false }
      return true
    }
    let first = steps.reversed().first {
      if case .changed(.earlier) = $0.what { return true }
      return false
    }
    return first.map { max(1, Int(now.timeIntervalSince($0.at) / (7 * 86_400))) } ?? 1
  }

  private func sleepFacts(_ facts: inout Facts) {
    guard situation.intersection(Lines.noSleepTimes).isEmpty else { return }
    let tracked = Days.once(read, before: now).filter { sleep in
      sleep.from == .sleep && state.since.map { sleep.night >= $0 } != false
    }
    let found = tracked.filter {
      state.forgotLast != $0.night
        && Clock.nights(from: $0.night, to: night) <= Numbers.wakeUpsShown
    }.suffix(Numbers.wakeUpsShown).map { SleepStart($0.night, $0.asleep) }
    facts[.sleepTracked] = Fact(!tracked.isEmpty, source: .told, asOf: now)
    if !found.isEmpty {
      facts[.recentSleepStarts] = Fact(
        found, source: .measured(nights: found.count), asOf: now)
    }
  }

  /// When they got up lately, from a sleep tracker only. A night that isn't known is left out.
  private func wakeUps(hidden: Bool) -> Fact<[WakeUp]>? {
    let found = Days.once(read, before: now).filter { sleep in
      sleep.from == .sleep && state.forgotLast != sleep.night
        && state.since.map { sleep.night >= $0 } != false
        && Clock.nights(from: sleep.night, to: night) <= Numbers.wakeUpsShown
    }.suffix(Numbers.wakeUpsShown).map { WakeUp($0.night, $0.wake) }
    guard !hidden, !found.isEmpty else { return nil }
    return Fact(found, source: .measured(nights: found.count), asOf: now)
  }

  /// A card may speak of a usual time once it has 14 nights and has moved under 30 minutes in a week.
  private var settled: Bool? {
    guard usual.week != nil, state.typed == nil else { return nil }
    let window = Usual.last(Numbers.window, of: nights, before: night)
    let before = Usual.last(
      Numbers.window, of: nights, before: night.adding(-7, in: calendar))
    guard window.count >= Numbers.settledNights, before.count >= Numbers.nightsNeeded
    else { return false }
    let moved = Clock.short(
      Clock.middle(before.map(\.asleep)), Clock.middle(window.map(\.asleep)))
    return abs(moved) < Double(Numbers.settledMoved)
  }

  private func lastNight(_ facts: inout Facts, hidden: Bool) {
    let last = Days.once(read, before: now).last { sleep in
      state.forgotLast.map { sleep.night > $0 } != false
        && state.since.map { sleep.night >= $0 } != false
    }
    // Ends the evening after it.
    let fresh =
      last.flatMap { sleep in
        sleep.from == .sleep && Clock.nights(from: sleep.night, to: night) <= 1
          ? Clock.date(day: sleep.night.adding(1, in: calendar), at: .init(18), in: calendar)
          : nil
      }
    guard !hidden, let last, let fresh else {
      facts[.lastNightMinutes] = Fact(nil, source: .measured(nights: 0), asOf: now)
      facts[.lastNight] = Fact(nil, source: .measured(nights: 0), asOf: now)
      return
    }
    facts[.lastNightMinutes] = Fact(
      last.minutes, source: .measured(nights: 1), asOf: now, ends: fresh)
    facts[.lastNight] = Fact(
      Span(lock: last.day.asleep, unlock: last.day.wake), source: .measured(nights: 1),
      asOf: now, ends: fresh)
  }
}

extension FactKey where Value == Bool {
  /// The usual time has 14 nights behind it and has stopped moving.
  public static var sleepSettled: Self { .init("asleep.settled") }
}
