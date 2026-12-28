import Foundation
import Promises

/// Questions and offers for what the app has worked out. Each opens the page that answers it, and
/// takes its turn in `AskingOrder`.
extension Recipe {
  private static func connected(
    _ id: String, _ page: MessagePage, about topics: Set<Message.Topic>,
    shows: @escaping @Sendable (Context) -> Bool,
    words: @escaping @Sendable (Context) -> String
  ) -> Recipe {
    ask(
      id, about: topics, off: .questionsAboutYourTime, opens: page,
      shows: { shows($0) ? $0.forNow : nil }, words: { (words($0), nil) })
  }

  private static func said(_ name: String, _ context: Context) -> Bool {
    context.snapshot.plan != nil && context.snapshot.own[OwnKey<Bool>(name)] == true
  }

  static let unlockedOftenQuestion = connected(
    "ask-unlockedOften", .lockTimes, about: [.suggestion, .lockTime],
    // From Friday to Sunday the weekly review asks it, so it isn't asked here as well.
    shows: {
      $0.fact(.planAsks)?.contains(.unlockedOften) == true
        && ![6, 7, 1].contains($0.snapshot.night.weekday(in: $0.calendar))
    },
    words: { $0.words.anotherTimeQuestion })

  static let startEarlyQuestion = connected(
    "ask-start-early", .startEarly, about: [.suggestion],
    shows: { said("startsEarlyOften", $0) }, words: { $0.words.startEarlyQuestion })

  /// Its id is the one an answer on the page is heard as.
  static let signsQuestion = connected(
    "ask-healthSigns", .healthSigns, about: [.health, .suggestion],
    shows: { said("signsNotAsked", $0) }, words: { $0.words.signsQuestion })

  /// For someone setup didn't ask: the morning after a lock worked.
  static let notificationsQuestion = ask(
    "ask-notifications", about: [.suggestion], off: .questionsAboutYourTime, opens: .canUse,
    shows: { context in
      guard context.snapshot.plan != nil, context.snapshot.allowed[.notifications] == nil,
        context.snapshot.nights.last.map({ $0.locked && $0.start == .onTime }) == true
      else { return nil }
      return context.during(context.lastWake, context.on(context.day, 12))
    },
    words: { ($0.words.notificationsQuestion, nil) })

  static let justTheLockOffer = connected(
    "ask-justTheLock", .justTheLock, about: [.suggestion],
    shows: { context in
      guard case .paused(.chosen, _) = context.lock.state,
        let last = context.snapshot.nights.last(where: \.locked)?.night
      else { return false }
      return context.day >= last.adding(Numbers.pausedDaysBeforeJustLock, in: context.calendar)
    },
    words: { $0.words.justTheLock })
}
