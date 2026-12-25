import Foundation
import Promises

/// A friend's note that shows a notification. A goodnight shows none: the light goes out. No words
/// here say or hint when anyone did anything.
extension Recipe {
  static let friends = [goToBed, turnIn, gift]

  private static func friend(
    _ id: String, off: OffSwitch, about topics: Set<Message.Topic> = [],
    shows: @escaping @Sendable (Context) -> DateInterval?,
    words: @escaping @Sendable (Context) -> (title: String, detail: String?)?,
    buttons: @escaping @Sendable (Context) -> [Message.Button] = { _ in [] }
  ) -> Recipe {
    Recipe(
      id, [.friend], rank: .question, about: topics.union([.friends]), off: off, slot: .friend,
      opens: .friends, shows: shows, words: words, buttons: buttons)
  }

  static let goToBed = friend(
    "go-to-bed", off: .friendGoToBed,
    shows: { context in
      guard case .goToBed = context.event else { return nil }
      return context.forNow
    },
    words: { context in context.friend.map { ($0.name, context.words.goToBed) } },
    buttons: { context in
      [
        .say(context.words.lockAppsNow, .lock(.lockNow(from: .friend))),
        .say(context.words.notYet, .answer(message: "go-to-bed", .notNow)),
      ]
    })

  static let turnIn = friend(
    "turn-in", off: .friendNotes, about: [.question],
    shows: { context in
      guard case .turnIn(_, let time) = context.event else { return nil }
      return context.span(context.now, context.snapshot.night.date(at: time, in: context.calendar))
    },
    words: { context in
      guard case .turnIn(let friend, let time) = context.event else { return nil }
      return (context.words.turnIn(friend.name), context.words.tonightOnly(Words.time(time)))
    },
    buttons: { context in
      guard let id = context.friend?.id else { return [] }
      return [
        .say(context.words.yes, .friends(.answerTurnIn(with: id, yes: true))),
        .say(context.words.notTonight, .friends(.answerTurnIn(with: id, yes: false))),
      ]
    })

  /// By day only, from 9 in the morning until an hour before the lock. It waits for that.
  static let gift = friend(
    "gift", off: .friendNotes, about: [.windows],
    shows: { context in
      guard case .gave = context.event else { return nil }
      for offset in 0...2 {
        let day = context.today.adding(offset, in: context.calendar)
        guard var from = context.on(day, Numbers.giftFromHour) else { continue }
        let lock =
          context.lockSpan(of: day)?.lock ?? context.on(day, Numbers.nightFromHour) ?? from
        let until = lock.addingTimeInterval(-Double(Numbers.giftBeforeLockMinutes) * 60)
        from = max(from, context.now)
        if context.isNight(from) { continue }
        if from < until { return DateInterval(start: from, end: until) }
      }
      return nil
    },
    words: { context in
      guard case .gave(let friend, let window) = context.event else { return nil }
      return (context.words.gave(friend.name), context.words.yours(window))
    })
}
