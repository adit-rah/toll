import Foundation
import Promises

/// What the pages keep of an offer's words, in the shape they read it in.
private struct Said: Codable, Sendable, Equatable {
  let offer: UUID
  let title: Phrase
  let detail: Phrase?
  let accept: Phrase
  let keep: Phrase
}

/// And of what they ask once enough has happened.
private struct FewerNights: Codable, Sendable, Equatable {
  let weeks: Int
  let late: [Int]
  let yes: LockCommand
}

private struct LeaveOpen: Codable, Sendable, Equatable {
  let times: Int
  let weeks: Int
  let yes: LockCommand
}

extension Scenario {
  /// A change being offered, in the words the plan gives it for someone who locks at 11:10 pm.
  public enum OfferState: String, CaseIterable, Sendable {
    case later = "offer-later"
    case earlier = "offer-earlier"
    case weekends = "offer-weekends"
    case back = "offer-back"
    case thursdays = "offer-thursdays"
    case clocks = "offer-clocks"
    case early = "offer-early"

    private var said: (PlanChange, String, String, String, String) {
      let lock = TimeOfDay(23, 10)
      let then = Date(timeIntervalSince1970: 0)
      return switch self {
      case .later:
        (
          .lockLater(.init(23, 30)), "Move your lock to 11:30 pm?",
          "For 2 weeks you’ve usually fallen asleep around midnight. Your lock is at 11:10 pm.",
          "Move it to 11:30 pm", "Keep 11:10 pm"
        )
      case .earlier:
        (
          .earlier(lock: .init(22, 55)), "Lock at 10:55 pm from now on?",
          "You wanted more sleep, and last week went well. Go to bed when you feel sleepy.",
          "Lock at 10:55 pm", "Keep 11:10 pm"
        )
      case .weekends:
        (
          .weekends(lock: .init(0, 10), unlock: .init(8)), "Lock later on Friday and Saturday?",
          "You sleep about 1 hour later on those nights.", "Lock at 12:10 am", "Keep 11:10 pm"
        )
      case .back:
        (
          .goBack(lock: lock), "Go back to locking at 11:10 pm?",
          "Your apps have locked earlier for 2 weeks. You still fall asleep around 11:40 pm.",
          "Go back to 11:10 pm", "Keep 10:40 pm"
        )
      case .thursdays:
        (
          .oneWeekday(weekday: 5, lock: .init(23, 40)), "Lock later on Thursdays?",
          "Your last 3 Thursdays have run later.", "Lock at 11:40 pm on Thursdays",
          "Keep 11:10 pm"
        )
      case .clocks:
        (
          .clocksChange(lock: then), "Clocks go forward on Sunday.",
          // The plan puts the app's name first, and a stand-in has none to give.
          "Your lock can move 15 minutes earlier each night from Wednesday. Your wake-up time stays.",
          "Move it in small steps", "Keep my times"
        )
      case .early:
        (
          .earlyStart(Span(lock: then, unlock: then)), "Lock at 10:40 pm and wake at 6:30 am?",
          "You have something at 7:30 am tomorrow. Apps unlock when your alarm rings.",
          "Yes, for tonight", "Keep my usual times"
        )
      }
    }

    func stand(_ now: inout Snapshot) {
      let (change, title, detail, accept, keep) = said
      let offer = PlanOffer(
        id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 8)), change: change,
        ends: now.now.addingTimeInterval(3600))
      now.offer = offer
      let words = Said(
        offer: offer.id, title: Phrase(title), detail: Phrase(detail), accept: Phrase(accept),
        keep: Phrase(keep))
      now.facts[FactKey<Said>("plan.offerSaid")] = Fact(words, source: .told, asOf: now.now)
    }
  }

  /// What the pages that look back, and the plan's own questions, need to have happened.
  public enum PastState: String, CaseIterable, Sendable {
    case firstWeek = "nights-first"
    case week = "nights-week"
    case fourWeeks = "nights-month"
    case same = "weeks-same"
    case longer = "weeks-longer"
    case sooner = "asks-sooner"
    case kept = "asks-kept"
    case asFar = "asks-as-far"
    case newClock = "new-clock"
    case fewer = "asks-fewer"
    case leaveOpen = "asks-leave-open"
    /// A Friday, when the weekly review asks about unlocks.
    case unlocks = "asks-unlocked"
    /// A week with two evenings nobody wrote down.
    case fiveEvenings = "nights-five"
    /// A week of someone who was told nothing is asked.
    case quiet = "nights-quiet"
    /// Something of each kind for the notes for a doctor.
    case notes = "notes-lines"
    /// Months in: the usual times are known, and the plan has changed since it began.
    case months = "months-in"
    /// Seven nights that usually began at 11:42 pm, a review on Sunday, and 3 changes since November.
    case shown = "nights-shown"
    /// A Sunday after a week that went well, for someone who wants more sleep.
    case wantsMore = "week-wants-more"

    func stand(_ now: inout Snapshot) {
      let calendar = now.calendar
      let today = Night(containing: now.now, in: calendar)
      // The Sunday before the made-up week's Wednesday and Friday.
      let sunday = Night(year: 2026, month: 12, day: 20)
      func tell<V>(_ key: FactKey<V>, _ value: V) {
        now.facts[key] = Fact(value, source: .told, asOf: now.now)
      }
      func nights(_ count: Int, before: Night, late: Int) {
        now.past = (1...count).reversed().map { ago in
          let night = before.adding(-ago, in: calendar)
          return PastNight(
            night,
            NightRecord(
              night: night,
              planned: night.span(lock: .init(23, 10), unlock: .init(7), in: calendar),
              start: ago <= late ? .late(minutes: 40) : .onTime,
              end: .onTime, version: 1))
        }
      }
      /// Three changes, the first in November, so "Your plan so far" has something to say.
      func changedSinceNovember() {
        let days = [(12, 7), (11, 23), (11, 9)].compactMap { month, day in
          Night(year: 2026, month: month, day: day).date(at: .init(12), in: calendar)
        }
        now.planHistory = days.map {
          PlanEvent(at: $0, what: .byHand(.lock, .init(23, 10)))
        }
      }
      switch self {
      case .shown:
        // Minutes after 11 pm that they fell asleep, and after 7 am that they got up.
        let slept = [(32, 0), (16, -8), (42, 2), (96, 10), (74, 20), (51, 45), (24, -5)]
        let week = slept.enumerated().map { place, one in
          (night: today.adding(place - slept.count, in: calendar), asleep: one.0, awake: one.1)
        }
        tell(.recentSleepStarts, week.map { SleepStart($0.night, TimeOfDay(23).adding($0.asleep)) })
        tell(.recentWakeUps, week.map { WakeUp($0.night, TimeOfDay(7).adding($0.awake)) })
        tell(.lastReview, sunday)
        changedSinceNovember()
        // The newest of the 3 is this week's, so there's something being tried.
        if let added = today.adding(-4, in: calendar).date(at: .init(12), in: calendar) {
          now.planHistory[0] = PlanEvent(at: added, what: .added(.dimLights))
        }
      case .months:
        let measured = Source.measured(nights: 60)
        now.facts[.asleep] = Fact(TimeOfDay(23, 45), source: measured, asOf: now.now)
        now.facts[.awake] = Fact(TimeOfDay(6, 55), source: measured, asOf: now.now)
        now.facts[.asleepWeekend] = Fact(TimeOfDay(0, 40), source: measured, asOf: now.now)
        now.facts[.awakeWeekend] = Fact(TimeOfDay(8, 50), source: measured, asOf: now.now)
        changedSinceNovember()

      case .unlocks:
        nights(21, before: sunday, late: 1)
        tell(.lastReview, sunday.adding(-7, in: calendar))
        now.now =
          sunday.adding(5, in: calendar).date(at: .init(18), in: calendar) ?? now.now
        tell(.planAsks, [.unlockedOften])
      case .fiveEvenings:
        PastState.week.stand(&now)
        let missing = [-6, -3].map { sunday.adding($0, in: calendar) }
        let known = now.facts.value(.freeMinutes, at: now.now) ?? []
        tell(.freeMinutes, known.filter { !missing.contains($0.night) })
      case .quiet:
        PastState.week.stand(&now)
        now.situation = .newBaby
      case .notes:
        tell(.asleep, TimeOfDay(0, 10))
        now.nights = (1...28).reversed().map { ago in
          let night = today.adding(-ago, in: calendar)
          let late = ago <= 9 ? night.date(at: .init(3, 20), in: calendar) : nil
          return NightRecord(
            night: night, planned: nil, start: .onTime, end: .onTime,
            unlocks: late == nil ? 0 : 1, version: 1, unlockedAt: [late].compactMap { $0 })
        }
      // Too few nights for a review, so the first week is still on.
      case .firstWeek: nights(2, before: sunday, late: 0)
      case .wantsMore:
        PastState.week.stand(&now)
        tell(.wantsMoreSleep, true)
      case .week:
        changedSinceNovember()
        nights(21, before: sunday, late: 1)
        let mornings = [2, -3, 4, -1, -4, 65, 80].enumerated().map { place, off in
          WakeUp(sunday.adding(place - 7, in: calendar), TimeOfDay(7).adding(off))
        }
        tell(.recentWakeUps, mornings)
        // Two weeks of free time, from a Sunday: 4 hours, then 6.
        tell(
          .freeMinutes,
          [50, 20, 40, 30, 15, 55, 30, 50, 20, 110, 30, 15, 45, 90].enumerated().map {
            FreeMinutes(night: sunday.adding($0 - 14, in: calendar), minutes: $1)
          })
        tell(.awake, TimeOfDay(7))
        tell(.lastReview, sunday.adding(-7, in: calendar))
      case .fourWeeks:
        nights(30, before: today, late: 4)
        tell(.asksAfternoons, true)
        tell(.illNights, (25...29).map { today.adding(-$0, in: calendar) })
      case .same: tell(.twelveWeeks, TwelveWeeks(.same, before: 400, after: 402))
      case .longer: tell(.twelveWeeks, TwelveWeeks(.longer, before: 400, after: 425))
      case .sooner:
        tell(.planAsks, [.sooner])
        tell(.lockMoved, LockMoved(minutes: 30, weeks: 2))
      case .kept: tell(.planAsks, [.keptEightWeeks])
      case .asFar: tell(.planAsks, [.asFarAsItGoes])
      case .newClock: tell(.zoneChanged, today)
      case .fewer:
        tell(FactKey("plan.fewerNights"), FewerNights(weeks: 8, late: [1, 5], yes: .resume))
      case .leaveOpen:
        tell(FactKey("lock.leaveOpen"), LeaveOpen(times: 4, weeks: 2, yes: .resume))
      }
    }
  }
}
