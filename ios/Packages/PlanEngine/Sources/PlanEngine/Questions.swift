import Promises

extension Moment {
  func questions() -> [PlanQuestion] {
    var ask: [PlanQuestion] = waitsOnHealth ? [.health] : []
    // Asked again, since what they said is gone.
    for question in state.unsure.compactMap(\.question).sorted(by: { $0.rawValue < $1.rawValue })
    where !ask.contains(question) && !passes(question) { ask.append(question) }
    let answers = state.answers
    let lockOnly = !situation.intersection(Lines.lockOnly.union(Lines.quiet)).isEmpty
    let lock = (weeknight ?? proposed?.byWeekday[1])?.lock
    if lock?.isInDay == true, answers.sleepsInDay == nil, !ask.contains(.sleepsInDay) {
      ask.append(.sleepsInDay)
    }
    if times == nil, hours == nil { ask.append(.times) }
    if lockOnly || state.testRunning { return ask }
    let thinks = answers.keepsUp.contains(.cantStopThinking)
    if thinks, answers.bedTime == nil { ask.append(.bedTime) }
    if thinks, answers.lieAwake == nil { ask.append(.lieAwake) }
    if !situation.intersection(Offers.silencing).isEmpty { return ask }
    if weekendsRunLate { ask.append(.mornings) }
    if state.moves.steps >= Numbers.checkEvery, state.moves.steps % Numbers.checkEvery == 0,
      !measures, state.moves.sooner?.steps != state.moves.steps,
      !situation.contains(.troubleSleeping)
    {
      ask.append(.sooner)
    }
    if let review = Review(self) {
      if state.answers.awakeStops != true,
        state.waits.awake?.contains(where: { $0.review == review.night }) != true
      {
        ask.append(.awakeLonger)
      }
      let toldUs = Offers.recent(
        state.waits.unlockedAsked, within: Numbers.keepWaits, of: review.night)
      if unlockedOften(before: review.night), !toldUs { ask.append(.unlockedOften) }
      if state.moves.earlier >= Numbers.mostEarlier, short, !state.moves.saidAsFar,
        !situation.contains(.troubleSleeping)
      {
        ask.append(.asFarAsItGoes)
      }
      let answeredLately = Offers.recent(
        state.waits.helping, within: Numbers.quietAfterMove, of: review.night)
      if review.steadyWeeks >= Numbers.steadyWeeks, !answeredLately,
        !short || answers.enough == true,
        // Sleepy by day is a matter for a doctor, and never leads to good news.
        answers.sleepyByDay != true
      {
        ask.append(.keptEightWeeks)
      }
    }
    if answers.coffee == nil { ask.append(.coffee) }
    if answers.alarm == nil { ask.append(.wakes) }
    if answers.outside == nil { ask.append(.outside) }
    return ask
  }

  /// What the pages may ask. The words of the one left out aren't settled, so no page shows them.
  var asksAloud: [PlanQuestion] { questions().filter { $0 != .awakeLonger } }

  /// Nothing about their sleep is planned on just the lock, so it isn't asked about.
  private func passes(_ question: PlanQuestion) -> Bool {
    state.answers.justTheLock == true && (question == .health || question == .keepsUp)
  }

  /// In the second week, for someone who sleeps enough on work nights: a steady wake-up would
  /// cost anyone who doesn't their sleep.
  private var weekendsRunLate: Bool {
    guard let started = state.started, let week = times, let weekend = weekendTimes else {
      return false
    }
    return Numbers.secondWeek.contains(Clock.nights(from: started, to: night))
      && week.awake.minutes(to: weekend.awake) > Numbers.lateWeekend
      && week.asleep.forward(to: week.awake) >= Numbers.shortSleep
  }

  private var short: Bool { sleepMinutes.map { $0 < Numbers.shortSleep } ?? false }

  private func unlockedOften(before sunday: Night) -> Bool {
    records.filter {
      let ago = Clock.nights(from: $0.night, to: sunday)
      return ago >= 1 && ago <= 7 && $0.unlocks + $0.urgent > 0
    }.count >= Numbers.unlockedOften
  }
}
