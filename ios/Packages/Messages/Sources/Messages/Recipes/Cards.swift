import Foundation
import Promises
import SafetyCheck

/// The home screen's cards. One a day at most, and often none.
extension Recipe {
  static let cards = [
    coffeeCard, goOutsideCard, dimLightsCard, earlierTomorrow, ranLater, keepSaturday,
    napBefore, chargeAcross, tryNoCoffee, clocksSunday,
  ]

  private static func card(
    _ id: String, about topics: Set<Message.Topic>, needs: [Need] = [],
    opens: MessagePage = .tonight,
    shows: @escaping @Sendable (Context) -> DateInterval?,
    words: @escaping @Sendable (Context) -> (title: String, detail: String?)?,
    buttons: @escaping @Sendable (Context) -> [Message.Button] = { _ in [] }
  ) -> Recipe {
    Recipe(
      id, [.card], rank: .plan, about: topics, off: .cards,
      everyDays: Numbers.cardEveryDays, needs: needs, opens: opens, shows: shows, words: words,
      buttons: buttons)
  }

  /// In the morning, and before they leave home if they've said when.
  static let coffeeCard = card(
    "coffee-card", about: [.reminder, .suggestion],
    needs: [.planLine(.lastCoffee), .fact { $0.value(.drinksCoffeeLate, at: $1) != false }],
    // A tap shows what the time was worked out from.
    opens: .whyLastCoffee,
    shows: { context in
      // Put up on one day, and gone once they've said OK.
      guard context.settledAsleep != nil,
        !context.history.holds("coffee-card", at: context.now, calendar: context.calendar),
        context.history.kinds["coffee-card"]?.lastShown
          .map({ Context.date(of: $0, context.calendar) == context.day }) ?? true
      else { return nil }
      return context.during(
        context.on(context.day, Numbers.dayCardFromHour),
        context.leaving ?? context.on(context.day, Numbers.coffeeLineFromHour))
    },
    words: { context in
      context.moment(.lastCoffee).map { moment in
        (
          context.words.lastCoffee(context.clock(moment.at)),
          context.leaving.map { context.words.leaveAt(context.clock($0)) }
        )
      }
    },
    buttons: { context in
      guard let moment = context.moment(.lastCoffee) else { return [] }
      return [
        .say(context.words.ok, .answer(message: "coffee-card", .yes)),
        .open(context.words.why(context.clock(moment.at)), .whyLastCoffee),
      ]
    })

  static let goOutsideCard = card(
    "go-outside-card", about: [.reminder, .suggestion], needs: [.planLine(.goOutside)],
    opens: .whyGoOutside,
    shows: { context in
      guard context.settledWake, context.fact(.beenOutside) != true else { return nil }
      return context.during(context.wake, context.moment(.goOutside)?.at)
    },
    words: { context in
      context.moment(.goOutside).map {
        let words = context.words
        return (
          context.opensCurtains ? words.openTheCurtains : words.goOutside(context.clock($0.at)), nil
        )
      }
    })

  static let dimLightsCard = card(
    "dim-lights-card", about: [.reminder, .suggestion],
    needs: [.lockWillRun, .planLine(.dimLights)], opens: .whyDimLights,
    shows: { context in
      context.during(context.on(context.day, 17), context.moment(.dimLights)?.at)
    },
    words: { context in
      context.moment(.dimLights).map { (context.words.dimLightsAt(context.clock($0.at)), nil) }
    })

  static let earlierTomorrow = card(
    "earlier-tomorrow", about: [.suggestion, .earlierLock], needs: [.lockWillRun],
    shows: { context in
      // Nor once tonight's own times have been asked about and answered.
      guard context.minutesEarlierTomorrow != nil, context.snapshot.offer == nil,
        context.fact(.answeredTonight) != true,
        let lock = context.lockSpan(of: context.snapshot.night)?.lock
      else { return nil }
      // "Tomorrow" stops being true at midnight, and a widget may be an hour late.
      let latest = context.on(context.day, Numbers.sayTomorrowUntilHour) ?? lock
      return context.during(
        context.on(context.day, 17), min(lock.addingTimeInterval(-3600), latest))
    },
    words: { context in
      context.minutesEarlierTomorrow.map { (context.words.earlierTomorrow($0), nil) }
    })

  static let ranLater = card(
    "ran-later", about: [.comparison, .sleepTimes], opens: .usedSleep,
    shows: { context in
      guard (context.fact(.nightsRanLater) ?? 0) >= Numbers.ranLaterNights,
        (context.fact(.nightsKnown) ?? 0) >= Numbers.settledNights,
        !context.situation.contains(.away)
      else { return nil }
      return context.daytime
    },
    words: { context in
      context.fact(.nightsRanLater).map { (context.words.ranLater($0), nil) }
    })

  static let keepSaturday = card(
    "keep-saturday", about: [.suggestion, .sleepTimes],
    shows: { context in
      guard context.weekday == 6 || context.weekday == 7,
        (context.fact(.weekendLaterMinutes) ?? 0) > Numbers.weekendLaterMinutes,
        context.fact(.weekendsAreTheirs) != true,
        // Weekend sleep is never taken from someone who's short of it.
        (context.fact(.weeknightSleepMinutes) ?? 0) >= Numbers.enoughSleepMinutes
      else { return nil }
      return context.daytime
    },
    words: { ($0.words.keepSaturday, nil) })

  static let napBefore = card(
    "nap-before", about: [.nap, .suggestion], opens: .usedSleep,
    shows: { context in
      guard context.fact(.naps) == true, let nap = context.napBy else { return nil }
      return context.during(context.on(context.day, Numbers.dayCardFromHour), nap)
    },
    words: { context in
      context.napBy.map { (context.words.nap(before: context.clock($0)), nil) }
    })

  static let chargeAcross = card(
    "charge-across", about: [.suggestion], needs: [.lockWillRun],
    shows: { context in
      let recent = context.snapshot.nights.suffix(Numbers.unlockNightsAmong)
      guard recent.filter({ $0.unlocks + $0.urgent > 0 }).count >= Numbers.unlockNights,
        // One no is enough.
        (context.history.kinds["charge-across"]?.noes ?? 0) == 0
      else { return nil }
      return context.during(
        context.on(context.day, 17), context.lockSpan(of: context.snapshot.night)?.lock)
    },
    words: { ($0.words.chargeAcross, nil) })

  static let tryNoCoffee = card(
    "try-no-coffee", about: [.suggestion, .test], opens: .usedCoffee,
    shows: { context in
      guard context.fact(.drinksCoffeeLate) == true, context.fact(.testRunning) != true,
        (context.fact(.nightsKnown) ?? 0) >= Numbers.testNights,
        let asleep = context.settledAsleep, asleep.minutesAfterNoon >= 12 * 60
      else { return nil }
      return context.daytime
    },
    words: { ($0.words.tryNoCoffee, nil) })

  static let clocksSunday = card(
    "clocks-sunday", about: [.reminder, .suggestion],
    shows: { context in
      guard !context.situation.contains(.away), context.clocksChangeThisSunday else { return nil }
      return context.daytime
    },
    words: { ($0.words.clocksSunday, nil) })
}

extension Context {
  var daytime: DateInterval? {
    during(on(day, Numbers.dayCardFromHour), on(day, Numbers.dayCardUntilHour))
  }

  /// When they leave today: told, steady, and only on a weekday.
  var leaving: Date? {
    guard fact(.leavingChanges) != true, (2...6).contains(weekday), let at = fact(.leavesHome)
    else { return nil }
    return on(day, at.hour, at.minute)
  }

  var settledWake: Bool { steady(.awake) != nil }

  var napBy: Date? {
    settledAsleep.flatMap {
      let nap = $0.adding(-SafetyCheck.napBeforeSleepMinutes).rounded(to: 10)
      return on(day, nap.hour, nap.minute)
    }
  }

  /// Count back an hour from the first thing tomorrow. Nil unless that's earlier than they wake.
  var minutesEarlierTomorrow: Int? {
    guard let start = fact(.firstStartTomorrow), let awake = steady(.awake) else { return nil }
    let early = start.adding(-Numbers.startLeadMinutes).minutes(to: awake)
    guard early >= Numbers.earlyByMinutes else { return nil }
    return min(early, Numbers.earlyStartMostMinutes)
  }

  var clocksChangeThisSunday: Bool {
    guard let noon = on(day, 12),
      let change = calendar.timeZone.nextDaylightSavingTimeTransition(after: noon)
    else { return false }
    let days = calendar.dateComponents(
      [.day], from: calendar.startOfDay(for: noon), to: calendar.startOfDay(for: change)
    ).day
    return calendar.component(.weekday, from: change) == 1 && (1...4).contains(days ?? 0)
  }
}

extension FactKey where Value == Bool {
  fileprivate static var curtains: Self { .init("plan.opensCurtains") }
}

extension Context {
  /// Someone who can't get outside is told the curtains, and never to go out.
  var opensCurtains: Bool { fact(.curtains) == true }
}
