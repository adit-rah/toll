import Foundation
import Promises

/// The plan's offers, as questions. The plan decides when there is one; nothing changes unless
/// they say yes.
extension Recipe {
  private static func offer(
    _ id: String, _ topics: Set<Message.Topic> = [], lasting: Bool,
    words: @escaping @Sendable (Context, PlanChange) -> (title: String, detail: String?)?,
    labels: @escaping @Sendable (Context, PlanChange) -> (yes: String, no: String)?
  ) -> Recipe {
    let lastingTopics: Set<Message.Topic> = lasting ? [.planChange] : []
    return ask(
      id, about: topics.union(lastingTopics).union([.suggestion]), off: .suggestedTimes,
      everyDays: 1, opens: .offer,
      shows: { context in
        guard let offer = context.snapshot.offer, words(context, offer.change) != nil
        else { return nil }
        // A question about tonight is over at the lock.
        let lock = offer.change.isTonightOnly ? context.lockSpan(of: context.snapshot.night) : nil
        return context.during(context.now, min(offer.ends, lock?.lock ?? offer.ends))
      },
      words: { context in context.snapshot.offer.flatMap { words(context, $0.change) } },
      buttons: { context in
        guard let offer = context.snapshot.offer, let said = labels(context, offer.change)
        else { return [] }
        return [
          .say(said.yes, .plan(.answer(offer.id, yes: true))),
          .say(said.no, .plan(.answer(offer.id, yes: false))),
        ]
      })
  }

  static let earlyStartOffer = offer(
    "offer-early-start", [.tonightOnly, .earlierLock, .sleepTimes], lasting: false,
    words: { context, change in
      guard case .earlyStart(let span) = change else { return nil }
      // After midnight that morning is today's, and the sentence would say "tomorrow".
      let evening = context.hour >= 12 && context.hour < Numbers.sayTomorrowUntilHour
      // The sentence says an alarm rings.
      let rings = context.alarm(after: context.day) != nil
      return (
        context.words.earlyStart(context.clock(span.lock), context.clock(span.unlock)),
        evening && rings
          ? context.fact(.firstStartTomorrow).map { context.words.somethingAt(Words.time($0)) }
          : nil
      )
    },
    labels: { context, _ in (context.words.yesTonight, context.words.keepUsual) })

  static let lateEventOffer = offer(
    "offer-late-event", [.tonightOnly], lasting: false,
    words: { context, change in
      guard case .lateEvent(let lock) = change else { return nil }
      return (
        context.words.lateTonight(context.clock(lock)),
        context.usualLock.map { context.words.ifNothing($0) }
      )
    },
    labels: { context, change in
      guard case .lateEvent(let lock) = change, let usual = context.usualLock else { return nil }
      return (context.words.lockAtButton(context.clock(lock)), context.words.keep(usual))
    })

  static let clocksOffer = offer(
    "offer-clocks", [.earlierLock, .sleepTimes], lasting: false,
    words: { context, change in
      guard case .clocksChange = change else { return nil }
      return (context.words.clocksForward, context.words.stepsDetail)
    },
    labels: { context, _ in (context.words.smallSteps, context.words.keepTimes) })

  static let earlierOffer = offer(
    "offer-earlier", [.earlierLock], lasting: true,
    words: { context, change in
      guard case .earlier(let lock) = change else { return nil }
      let wantedMore = context.fact(.wantsMoreSleep) == true
      return (
        context.words.fromNowOn(Words.time(lock)), context.words.wentWell(wantedMore: wantedMore)
      )
    },
    labels: { context, change in
      guard case .earlier(let lock) = change, let usual = context.usualLock else { return nil }
      return (context.words.lockAtButton(Words.time(lock)), context.words.keep(usual))
    })

  static let lockLaterOffer = offer(
    "offer-later", [.sleepTimes], lasting: true,
    words: { context, change in
      guard case .lockLater(let lock) = change else { return nil }
      return (context.words.moveLock(Words.time(lock)), nil)
    },
    labels: { context, change in
      guard case .lockLater(let lock) = change, let usual = context.usualLock else { return nil }
      return (context.words.moveIt(Words.time(lock)), context.words.keep(usual))
    })

  static let lockSoonerOffer = offer(
    "offer-sooner", [.earlierLock, .sleepTimes], lasting: true,
    words: { context, change in
      guard case .lockSooner(let lock) = change else { return nil }
      return (context.words.fromNowOn(Words.time(lock)), nil)
    },
    labels: { context, change in
      guard case .lockSooner(let lock) = change, let usual = context.usualLock else { return nil }
      return (context.words.lockAtButton(Words.time(lock)), context.words.keep(usual))
    })

  static let weekendsOffer = offer(
    "offer-weekends", [.comparison], lasting: true,
    words: { context, change in
      guard case .weekends = change else { return nil }
      return (context.words.weekendsLater, nil)
    },
    labels: { context, change in
      guard case .weekends(let lock, _) = change, let usual = context.usualLock else { return nil }
      return (context.words.lockAtButton(Words.time(lock)), context.words.keep(usual))
    })

  static let weekdayOffer = offer(
    "offer-weekday", [.comparison], lasting: true,
    words: { context, change in
      guard case .oneWeekday(let weekday, _) = change else { return nil }
      let day = Words.weekday(weekday)
      return (context.words.weekdayLater(day), context.words.ranLaterDays(day))
    },
    labels: { context, change in
      guard case .oneWeekday(let weekday, let lock) = change, let usual = context.usualLock
      else { return nil }
      return (
        context.words.lockOnDay(Words.time(lock), Words.weekday(weekday)),
        context.words.keep(usual)
      )
    })

  /// Not counted as a change to the plan: it gives back a later lock they had, which is what someone
  /// needs right after saying yes to the health question.
  static let goBackOffer = offer(
    "offer-go-back", [.goingBack], lasting: false,
    words: { context, change in
      guard case .goBack(let lock) = change else { return nil }
      return (
        context.words.goBackQuestion(Words.time(lock)),
        context.steady(.asleep).map { context.words.lockedEarlier(asleep: Words.time($0)) }
      )
    },
    labels: { context, change in
      guard case .goBack(let lock) = change, let usual = context.usualLock else { return nil }
      return (context.words.goBack(Words.time(lock)), context.words.keep(usual))
    })
}

extension Context {
  /// The lock time they have now.
  var usualLock: String? { lockSpan(of: snapshot.night).map { clock($0.lock) } }
}
