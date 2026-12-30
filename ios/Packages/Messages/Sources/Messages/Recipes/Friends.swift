import Foundation
import Promises

/// A friend's note that shows a notification. They turned Friends on, so it's something they asked
/// for, in the friend's name and never as advice. A goodnight shows none: the light goes out. No words
/// here say or hint when anyone did anything.
extension Recipe {
  static let friends = [goToBed, turnIn, gift]

  private static func friend(
    _ id: String, opens: MessagePage, off: OffSwitch, about topics: Set<Message.Topic> = [],
    shows: @escaping @Sendable (Context) -> DateInterval?,
    words: @escaping @Sendable (Context) -> (title: String, detail: String?)?,
    buttons: @escaping @Sendable (Context) -> [Message.Button] = { _ in [] }
  ) -> Recipe {
    Recipe(
      id, [.friend], rank: .question, about: topics.union([.friends, .theyAsked]), off: off,
      slot: .friend,
      opens: opens, shows: shows, words: words, buttons: buttons)
  }

  static let goToBed = friend(
    "go-to-bed", opens: .goToBed, off: .friendGoToBed,
    shows: { context in
      guard case .goToBed = context.event else { return nil }
      return context.forNow
    },
    words: { context in
      context.friend.map { (context.words.called($0.name), context.words.goToBed) }
    },
    buttons: { context in
      guard case .goToBed(let friend, let mayLock) = context.event else { return [] }
      let id = friend.id
      let notYet = Message.Button.say(
        context.words.notYet, .answer(message: "go-to-bed.\(id.uuidString)", .notNow))
      guard mayLock, context.mayOfferEarlierLock else { return [notYet] }
      return [.say(context.words.lockAppsNow, .lock(.lockNow(from: .friend))), notYet]
    })

  static let turnIn = friend(
    "turn-in", opens: .turnInAsk, off: .friendNotes,
    shows: { context in
      guard case .turnIn(_, let time, _) = context.event, !context.isNight else { return nil }
      return context.span(context.now, context.snapshot.night.date(at: time, in: context.calendar))
    },
    words: { context in
      guard case .turnIn(let friend, let time, _) = context.event else { return nil }
      return (
        context.words.turnIn(context.words.called(friend.name)),
        context.words.tonightOnly(Words.time(time))
      )
    },
    buttons: { context in
      guard case .turnIn(let friend, _, let mayAccept) = context.event else { return [] }
      let no = Message.Button.say(
        context.words.notTonight, .friends(.answerTurnIn(with: friend.id, yes: false)))
      guard mayAccept else { return [no] }
      return [.say(context.words.yes, .friends(.answerTurnIn(with: friend.id, yes: true))), no]
    })

  /// By day only, from 9 in the morning, or from their unlock if that's later, until an hour before
  /// the lock. It waits for that.
  static let gift = friend(
    "gift", opens: .givenToYou, off: .friendNotes, about: [.windows],
    shows: { context in
      guard case .gave = context.event else { return nil }
      for offset in 0...2 {
        let day = context.day.adding(offset, in: context.calendar)
        guard let nine = context.on(day, Numbers.giftFromHour),
          let from = context.byDay(max(nine, context.now))
        else { continue }
        // The next lock after that moment, which for a late riser is tomorrow's.
        let evening = Context.date(of: from, context.calendar)
        let locks = (-1...1).compactMap {
          context.lockSpan(of: evening.adding($0, in: context.calendar))?.lock
        }
        let lock =
          locks.first { $0 > from } ?? context.on(evening, Numbers.unknownNightFromHour) ?? from
        let until = lock.addingTimeInterval(-Double(Numbers.giftBeforeLockMinutes) * 60)
        if from < until { return DateInterval(start: from, end: until) }
      }
      return nil
    },
    words: { context in
      guard case .gave(let friend, let window) = context.event else { return nil }
      return (context.words.gave(context.words.called(friend.name)), context.words.yours(window))
    })
}
