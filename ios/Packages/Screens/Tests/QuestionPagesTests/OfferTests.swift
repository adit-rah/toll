import Foundation
import Promises
import Testing

@testable import QuestionPages

/// The offer's page, worded by the plan for a real phone.
private func drawn(_ change: PlanChange, wantsMore: Bool = false) async -> Page {
  let phone = await Phone(.offer)
  if wantsMore {
    _ = await phone.planner.send(.told(question: "wantsMore", answers: ["yes"]), at: phone.now)
  }
  var now = phone.snapshot
  let offer = PlanOffer(id: UUID(), change: change, ends: phone.now + 3600)
  now.offer = offer
  now.facts[.offerSaid] = Fact(
    OfferSaid(offer.id, phone.planner.words(for: offer, name: "Dusk", at: phone.now)),
    source: .told, asOf: phone.now)
  return Questions.page(.offer, Questions.start(.offer, now), now)
}

private func said(_ page: Page) -> [String] {
  ([page.title, page.lead, page.main?.label] + page.others.map(\.label)).compactMap {
    $0?.text.replacingOccurrences(of: "\u{a0}", with: " ")
  }
}

@Suite struct OfferTests {
  @Test func anEarlierLockReadsAsDrawn() async {
    let page = await drawn(.earlier(lock: TimeOfDay(22, 55)), wantsMore: true)
    #expect(
      said(page) == [
        "Lock at 10:55 pm from now on?",
        "You wanted more sleep, and last week went well. Go to bed when you feel sleepy.",
        "Lock at 10:55 pm", "Keep 11:10 pm", "Not now",
      ])
  }

  @Test func aLaterLockNamesWhenTheyFallAsleep() async {
    let page = await drawn(.lockLater(TimeOfDay(23, 30)))
    #expect(
      said(page) == [
        "Move your lock to 11:30 pm?",
        "For 2 weeks you’ve usually fallen asleep around 11:40 pm. Your lock is at 11:10 pm.",
        "Move it to 11:30 pm", "Keep 11:10 pm", "Not now",
      ])
  }

  @Test func weekendsAreAskedByDayName() async {
    let page = await drawn(.weekends(lock: TimeOfDay(0, 10), unlock: TimeOfDay(8, 0)))
    #expect(page.title?.text == "Lock later on Friday and Saturday?")
    #expect(page.main?.label.text == "Lock at 12:10 am")
  }
}
