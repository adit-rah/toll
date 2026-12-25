import Foundation
import Promises
import Testing

@testable import Messages

/// "Not now" and an answer hold for the day, wherever they were said.
struct PutOffTests {
  /// Every message that asks something or carries a button, each once, as some world showed it.
  private static let asked: [EveryRecipeTests.Seen] = {
    var ids: Set<String> = []
    return EveryRecipeTests.seen.filter { each in
      let asks = !each.recipe.surfaces.isDisjoint(with: [.question, .card])
      guard asks || !each.message.buttons.isEmpty, Messenger.takesFewer(each.message.topics),
        !ids.contains(each.recipe.id)
      else { return false }
      // The first world where it gets through.
      let through = messenger(each.context.history, calendar: each.context.calendar)
        .approved(each.recipe, each.context)
      guard through != nil else { return false }
      ids.insert(each.recipe.id)
      return true
    }
  }()

  private static func answering(_ seen: EveryRecipeTests.Seen) -> (Messenger, Context) {
    let asks = messenger(seen.context.history, calendar: seen.context.calendar)
    var context = seen.context
    context.history = asks.history
    return (asks, context)
  }

  private static func shows(_ asks: Messenger, _ seen: EveryRecipeTests.Seen) -> Bool {
    var context = seen.context
    context.history = asks.history
    return asks.approved(seen.recipe, context) != nil
  }

  @Test(arguments: [MessageAnswer.notNow, .yes, .no])
  func noneComesBackThatDay(_ answer: MessageAnswer) async {
    #expect(Self.asked.count > 20)
    for seen in Self.asked {
      let (asks, context) = Self.answering(seen)
      await asks.answered(seen.message.id, answer, at: context.now)
      #expect(!Self.shows(asks, seen), "\(seen.message.id) is back")

      // Every other look that day, on the home screen, a card or the widget's line.
      let date = Context.date(of: context.now, context.calendar)
      var later = context.snapshot
      while Context.date(of: later.now, context.calendar) == date {
        let looks = [
          asks.message(for: later), asks.question(for: later), asks.card(for: later),
        ]
        let back = looks.contains { $0?.message.id == seen.message.id }
        #expect(!back, "\(seen.message.id) is back at \(later.now)")
        later.now += 1800
      }
    }
  }

  /// The buttons that send something else: the plan, the evening, a friend.
  @Test func aButtonThatSendsSomethingElseIsAnAnswerToo() async {
    var tried: Set<String> = []
    for seen in Self.asked {
      for button in seen.message.buttons {
        switch button.command {
        case .plan(.answer), .evening(.freeTimeWas), .friends(.answerTurnIn), .answer: break
        default: continue
        }
        let (asks, context) = Self.answering(seen)
        asks.shown(seen.message.id, at: context.now)
        await asks.heard(button.command, at: context.now)
        #expect(!Self.shows(asks, seen), "\(seen.message.id) after \(button.label.text)")
        tried.insert(seen.recipe.id)
      }
    }
    #expect(tried.isSuperset(of: ["offer-earlier", "free-time-spent", "turn-in", "go-to-bed"]))
  }

  /// A page sends both what was chosen and that it was answered.
  @Test func oneTapPassedOnTwiceCountsOnce() async {
    let asks = messenger()
    let now = rich(.init(18, 0)).now
    await asks.heard(.plan(.told(question: "coffee", answers: ["no"])), at: now)
    await asks.answered("ask-coffee", .yes, at: now)
    #expect(asks.history.kinds["ask-coffee"]?.done == 1)
  }

  @Test func theOfferPagePutsTodaysOfferOff() async {
    let asks = messenger()
    let now = rich(.init(18, 0)).now
    asks.shown("offer-earlier", at: now)
    await asks.answered("offer", .notNow, at: now)
    #expect(asks.history.held["offer-earlier"] == now)
    #expect(asks.history.held["offer-later"] == now)
  }
}
