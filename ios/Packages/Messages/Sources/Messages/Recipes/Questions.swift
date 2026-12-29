import Alarm
import Foundation
import Promises

extension Recipe {
  /// The queue: an early start, a late event, the clock change, Friday's alarm, the weekly review,
  /// then questions about the plan.
  static let questions = [
    healthCheck, earlyStartOffer, lateEventOffer, clocksOffer, saturdayAlarm, reviewLine,
    calendarQuestion, appleHealthQuestion, coffeeQuestion,
    wakesQuestion, outsideQuestion, leaveHomeQuestion, earlierOffer, lockLaterOffer,
    lockSoonerOffer,
    weekendsOffer, weekdayOffer, goBackOffer, soonerQuestion, asFarQuestion, keptQuestion,
    morningsQuestion, unlockedOftenQuestion, startEarlyQuestion, signsQuestion,
    notificationsQuestion, justTheLockOffer, wantsMoreQuestion, stillIll,
    askAboutAtHome, howSlept,
    freeTimeSpent,
  ]

  static func ask(
    _ id: String, about topics: Set<Message.Topic>, off: OffSwitch, everyDays: Int? = nil,
    needs: [Need] = [], opens: MessagePage = .tonight,
    shows: @escaping @Sendable (Context) -> DateInterval?,
    words: @escaping @Sendable (Context) -> (title: String, detail: String?)?,
    buttons: @escaping @Sendable (Context) -> [Message.Button] = { _ in [] }
  ) -> Recipe {
    Recipe(
      id, [.question], rank: .question, about: topics.union([.question]), off: off,
      everyDays: everyDays, needs: needs, opens: opens, shows: shows, words: words,
      buttons: buttons)
  }

  /// A setup question the plan asks until it's answered. A tap opens the page with the answers.
  private static func setup(
    _ id: String, _ page: MessagePage, about topics: Set<Message.Topic> = [],
    unless known: @escaping @Sendable (Context) -> Bool,
    words: @escaping @Sendable (Context) -> (title: String, detail: String?)?
  ) -> Recipe {
    ask(
      id, about: topics.union([.suggestion]), off: .questionsAboutYourTime, opens: page,
      shows: { $0.snapshot.plan == nil || known($0) ? nil : $0.forNow }, words: words)
  }

  /// Asked once, in place of the first earlier lock, nap or test that would have been offered.
  static let healthCheck = ask(
    "ask-health", about: [.health], off: .suggestedTimes, opens: .healthCheck,
    shows: { $0.health == .notAsked || $0.lostHealth ? $0.forNow : nil },
    words: { ($0.words.healthQuestion, $0.words.healthDetail) })

  /// Asked only the day before an early start, the one day a yes would change the night.
  static let calendarQuestion = ask(
    "ask-calendar", about: [.suggestion], off: .questionsAboutYourTime, opens: .askCalendar,
    shows: { context in
      guard context.snapshot.plan != nil, context.snapshot.allowed[.calendar] == nil,
        context.snapshot.own[OwnKey<Bool>("calendarDeclined")] != true,
        context.snapshot.nights.count >= Numbers.nightsBeforeCalendar,
        // An alarm for tomorrow alone, before apps unlock: the sign there is without a calendar.
        let once = context.snapshot.own[.alarm]?.once, once.night == context.day,
        let time = once.time, let unlock = context.usualSpan(of: context.day)?.unlock,
        let rings = context.on(context.day.adding(1, in: context.calendar), time.hour, time.minute),
        rings < unlock
      else { return nil }
      return context.forNow
    },
    words: { ($0.words.calendarQuestion, $0.words.calendarChanges) })

  static let appleHealthQuestion = ask(
    "ask-apple-health", about: [.suggestion], off: .questionsAboutYourTime, opens: .canUse,
    shows: { context in
      guard let plan = context.snapshot.plan, context.snapshot.allowed[.health] == nil
      else { return nil }
      switch plan.from {
      case .sleep(let nights) where nights > 0:
        return context.fact(.healthHasMore) == true ? context.forNow : nil
      case .steps: return nil
      default: return context.forNow
      }
    },
    words: { context in
      let words = context.words
      return context.fact(.healthHasMore) == true
        ? (words.stepsQuestion, words.stepsChange)
        : (words.appleHealthQuestion, words.appleHealthChanges)
    })

  static let coffeeQuestion = setup(
    "ask-coffee", .askCoffee, unless: { $0.fact(.drinksCoffeeLate) != nil },
    words: { ($0.words.coffeeQuestion, $0.words.changesPlan) })

  static let wakesQuestion = setup(
    "ask-wakes", .askWakes, about: [.sleepTimes], unless: { $0.snapshot.plan?.line(.alarm) != nil },
    words: { ($0.words.wakesQuestion, $0.words.wakesChanges) })

  static let outsideQuestion = setup(
    "ask-outside", .askOutside, unless: { $0.snapshot.plan?.line(.goOutside) == nil },
    words: { ($0.words.outsideQuestion, $0.words.outsideChanges) })

  static let leaveHomeQuestion = setup(
    "ask-leaving", .askLeaving,
    unless: {
      $0.fact(.leavesHome) != nil || $0.fact(.leavingChanges) == true
        || $0.fact(.drinksCoffeeLate) != true
    },
    words: { ($0.words.leaveHomeQuestion, $0.words.helpsCoffee) })

  /// A question about how the plan is going, asked for as long as the plan asks it. It waits its
  /// turn with the rest, and is held back wherever a suggestion is.
  private static func going(
    _ id: String, _ page: MessagePage, _ question: PlanQuestion, everyDays: Int? = nil,
    also: Set<Message.Topic> = [],
    words: @escaping @Sendable (Context) -> (title: String, detail: String?)?
  ) -> Recipe {
    ask(
      id, about: also.union([.suggestion, .planChange, .sleepTimes]), off: .questionsAboutYourTime,
      everyDays: everyDays, opens: page,
      shows: { $0.fact(.planAsks)?.contains(question) == true ? $0.forNow : nil }, words: words)
  }

  /// Comes round again after more steps, so it's never crossed off.
  static let soonerQuestion = going(
    "ask-sooner", .askSooner, .sooner, everyDays: 14,
    words: { ($0.words.soonerQuestion, nil) })

  static let asFarQuestion = going(
    "ask-as-far", .askAsFar, .asFarAsItGoes, also: [.earlierLock],
    words: { ($0.words.asFarQuestion, nil) })

  /// Opens how sleepy they are by day, which goes on to whether the plan helps.
  static let keptQuestion = going(
    "ask-kept", .sleepyByDay, .keptEightWeeks, words: { ($0.words.keptQuestion, nil) })

  /// Once: the second week is over before it could come round.
  static let morningsQuestion = going(
    "your-mornings", .yourMornings, .mornings, everyDays: 14,
    words: { context in
      guard let week = context.fact(.awake), let weekend = context.fact(.awakeWeekend) else {
        return nil
      }
      return (context.words.laterOnWeekends(week.minutes(to: weekend)), nil)
    })

  static let saturdayAlarm = ask(
    "ask-saturday", about: [.reminder], off: .questionsAboutYourTime, everyDays: 1,
    needs: [.allowed(.alarms), .planLine(.alarm)], opens: .askSaturday,
    shows: { context in
      guard context.weekday == 6, context.alarm(after: context.day) != nil,
        // Away was told that suggestions stop, and this goes with them.
        context.situation.isDisjoint(with: AskingOrder.promisedQuiet.union(.away))
      else { return nil }
      // Over before the lock, and while it's still today however late it's drawn.
      guard let lock = context.lockSpan(of: context.day)?.lock,
        let latest = context.on(context.day, Numbers.sayTomorrowUntilHour)
      else { return nil }
      return context.during(context.on(context.day, 17), min(lock, latest))
    },
    words: { ($0.words.timeTomorrow, $0.words.saturday) })

  static let howSlept = ask(
    "how-slept", about: [.suggestion], off: .questionsAboutYourTime, everyDays: 1,
    opens: .howSlept,
    shows: { context in
      guard let slept = context.fact(.lastNightMinutes), slept < Numbers.shortNightMinutes
      else { return nil }
      return context.during(context.lastWake, context.on(context.day, 12))
    },
    words: { ($0.words.howSleptQuestion, nil) },
    buttons: {
      [
        .say($0.words.well, .answer(message: "how-slept", .yes)),
        .open($0.words.badly, .planForToday),
      ]
    })

  static let freeTimeSpent = ask(
    "free-time-spent", about: [.suggestion], off: .questionsAboutYourTime, everyDays: 3,
    opens: .freeTimeSpent,
    shows: { context in
      // Asked only about a free time there was.
      guard context.snapshot.lastFreeTime != nil else { return nil }
      return context.during(context.lastWake, context.on(context.day, 12))
    },
    words: { ($0.words.freeTimeQuestion, nil) },
    buttons: {
      [
        .say($0.words.yes, .evening(.freeTimeWas(wellSpent: true))),
        .say($0.words.no, .evening(.freeTimeWas(wellSpent: false))),
      ]
    })

  static let reviewLine = ask(
    "review-line", about: [.suggestion], off: .weeklyReview, everyDays: 7, opens: .weeklyReview,
    shows: { context in
      guard context.weekday == 1, context.enoughNightsForReview else { return nil }
      return context.during(context.wake, context.on(context.day, Numbers.dayCardUntilHour))
    },
    words: { ($0.words.reviewReadyLine, nil) })
}
