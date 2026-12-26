import Foundation
import Promises

extension Moment {
  /// Something it worked out, dropped. It may learn it again from the nights that follow.
  mutating func forget(_ fact: String) {
    if fact.hasPrefix("lastNight") {
      // From noon on, `night` is the one still to come.
      state.forgotLast = Days.once(read, before: now).last?.night ?? night
    } else if fact.hasPrefix("asleep") || fact.hasPrefix("awake") {
      forgetNights()
      state.long = LongLook()
      state.typed = nil
      // The night stops moving until there's a new baseline to check it against. Where it started
      // from is the lock's time, not a sleep time, so the way back is kept.
      state.moves.steps = 0
      state.moves.reference = nil
      state.moves.baseAsleep = nil
      state.moves.baseLock = nil
      state.moves.holdUntil = nil
      state.moves.sooner = nil
      state.moves.verdict = nil
    } else if fact == FactKey<[WakeUp]>.recentWakeUps.id
      || fact == FactKey<[SleepStart]>.recentSleepStarts.id
    {
      forgetNights()
    } else if fact == FactKey<HealthAnswer>.healthAnswer.id {
      // Asked again before anything it would allow.
      state.answers.health = nil
      state.unsure.remove(.health)
    } else if fact == FactKey<Bool>.fallsAsleepInDay.id {
      state.answers.sleepyByDay = nil
      state.unsure.remove(.sleepyByDay)
    }
  }

  private mutating func forgetNights() {
    state.since = night
    state.forgotAt = now
    state.days = []
  }

  /// Every night, answer and change it kept. The lock keeps its times.
  mutating func forgetEverything() {
    var fresh = State()
    fresh.since = night
    fresh.forgotAt = now
    fresh.zone = state.zone
    fresh.started = night
    state = fresh
  }
}
