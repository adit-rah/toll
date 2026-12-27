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

/// The same offers, from what the calendar said and by the real plan.
@Suite struct CalendarOfferTests {
  private func offered(_ phone: Phone) throws -> (page: Page, now: Snapshot) {
    var now = phone.snapshot
    let offer = try #require(now.offer)
    now.facts[.offerSaid] = Fact(
      OfferSaid(offer.id, phone.planner.words(for: offer, name: "Dusk", at: phone.now)),
      source: .told, asOf: phone.now)
    return (Questions.page(.offer, Questions.start(.offer, now), now), now)
  }

  private func evening(lastEnd: (Int, Int)? = nil, firstStart: (Int, Int)? = nil) async -> Phone {
    let phone = await Phone(.offer)
    func time(_ day: Int, _ of: (Int, Int)?) -> Date? {
      of.map {
        phone.at(day, $0.0, $0.1)
        return phone.now
      }
    }
    let end = time(1, lastEnd)
    let start = time(2, firstStart)
    phone.at(1, 17)
    phone.planner.calendarTimes(lastEnd: end, firstStart: start, at: phone.now)
    return phone
  }

  @Test func anEarlyStartReadsAsDrawn() async throws {
    let phone = await evening(firstStart: (7, 30))
    let page = try offered(phone).page
    #expect(page.title?.text.hasPrefix("Lock at") == true)
    #expect(
      page.lead?.text.replacingOccurrences(of: "\u{a0}", with: " ")
        .hasPrefix("You have something at 7:30 am tomorrow.") == true)
    #expect(said(page).suffix(3) == ["Yes, for tonight", "Keep my usual times", "Not now"])
  }

  @Test func aLateEventCanBeTakenKeptOrSkipped() async throws {
    let phone = await evening(lastEnd: (23, 30))
    let (page, now) = try offered(phone)
    #expect(
      said(page) == [
        "Lock at midnight tonight?",
        "You have an event until 11:30 pm. If you do nothing, apps lock at 11:10 pm.",
        "Lock at midnight",
        "Keep 11:10 pm", "Skip tonight",
      ])
    var state = Questions.start(.offer, now)
    let offer = try #require(now.offer)
    #expect(
      Questions.tap(.tap("skip"), on: .offer, &state, now) == [
        .send(.lock(.skipTonight)), .send(.plan(.answer(offer.id, yes: false))), .close,
      ])
  }

  @Test func skipIsOnlyForALateEvent() async throws {
    let phone = await evening(firstStart: (7, 30))
    let now = try offered(phone).now
    var state = Questions.start(.offer, now)
    #expect(Questions.tap(.tap("skip"), on: .offer, &state, now).isEmpty)
  }

  @Test func someoneCarefulIsAskedNothing() async {
    let phone = await Phone(.offer, health: "yes")
    phone.at(1, 17)
    phone.planner.calendarTimes(
      lastEnd: phone.now.addingTimeInterval(6.5 * 3600),
      firstStart: phone.now.addingTimeInterval(14 * 3600), at: phone.now)
    #expect(phone.planner.offer(at: phone.now) == nil)
    #expect(phone.drawn.main == nil)
  }
}
