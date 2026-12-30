import AllPages
import Foundation
import Messages
import Promises
import Proof
import QuestionPages
import StageRules
import StandIns
import Testing

/// An evening with nothing in the way of a question.
private func evening() -> Snapshot {
  Snapshot.standIn(
    People.losesTrack, at: TimeOfDay(18, 0), night: Night(year: 2026, month: 12, day: 23))
}

/// The same with a change on offer, worded as the app puts it there.
private func offering(_ change: PlanChange) -> Snapshot {
  var now = evening()
  let offer = PlanOffer(id: UUID(), change: change, ends: now.now.addingTimeInterval(3600))
  now.offer = offer
  let words = OfferWords(
    title: Phrase("Title"), detail: nil, accept: Phrase("Yes"), keep: Phrase("No"))
  now.facts[FactKey<OfferSaid>("plan.offerSaid")] = Fact(
    OfferSaid(offer.id, words), source: .told, asOf: now.now)
  return now
}

/// Home holding this recipe's line, opening what the recipe opens.
private func holding(_ recipe: Recipe, in now: Snapshot) -> Snapshot {
  var now = now
  let message = Message(
    id: recipe.id, rank: recipe.rank, title: Phrase("Line"), detail: nil, buttons: [],
    shows: DateInterval(start: now.now, duration: 3600), topics: recipe.topics, opens: recipe.opens)
  now.facts[FactKey<Message>("home.question")] = Fact(message, source: .told, asOf: now.now)
  return now
}

/// The page a tap on Home's line leads to, with what's sent by a tap there.
private func tapping(_ answer: String, from start: PageID, by first: PageInput, _ now: Snapshot)
  -> [AppCommand]
{
  guard var journey = Journey(AllPages.list, at: start, now) else { return [] }
  for step in journey.tap(first, now) {
    if case .go(let page) = step { journey.go(page, now) }
  }
  return journey.tap(.tap(answer), now).compactMap {
    if case .send(let command) = $0 { command } else { nil }
  }
}

private let lock = TimeOfDay(22, 30)

private let offers: [(recipe: String, change: PlanChange)] = {
  let at = evening().now.addingTimeInterval(4 * 3600)
  return [
    ("offer-early-start", .earlyStart(Span(lock: at, unlock: at.addingTimeInterval(8 * 3600)))),
    ("offer-late-event", .lateEvent(lock: at)), ("offer-clocks", .clocksChange(lock: at)),
    ("offer-earlier", .earlier(lock: lock)), ("offer-later", .lockLater(lock)),
    ("offer-sooner", .lockSooner(lock)),
    ("offer-weekends", .weekends(lock: lock, unlock: TimeOfDay(8))),
    ("offer-weekday", .oneWeekday(weekday: 5, lock: lock)), ("offer-go-back", .goBack(lock: lock)),
  ]
}()

private func recipe(_ id: String) throws -> Recipe {
  try #require(Recipe.all.first { $0.id == id })
}

@Suite struct OfferWaysTests {
  @Test(arguments: offers.indices) func homesLineIsAnsweredBothWays(_ index: Int) throws {
    let (id, change) = offers[index]
    let now = holding(try recipe(id), in: offering(change))
    let offer = try #require(now.offer)
    let said = { (button: String) in
      tapping(button, from: .tonight, by: .tap("question"), now)
    }
    #expect(said("accept") == [.plan(.answer(offer.id, yes: true))], "\(id)")
    #expect(said("keep") == [.plan(.answer(offer.id, yes: false))], "\(id)")
    if case .lateEvent = change {
      #expect(said("skip") == [.lock(.skipTonight), .plan(.answer(offer.id, yes: false))])
    }
  }

  @Test(arguments: offers.indices) func someoneCarefulIsAskedNothing(_ index: Int) throws {
    let (id, change) = offers[index]
    var now = holding(try recipe(id), in: offering(change))
    now.situation = .healthCaution
    #expect(tapping("accept", from: .tonight, by: .tap("question"), now) == [], "\(id)")
    #expect(tapping("keep", from: .tonight, by: .tap("question"), now) == [], "\(id)")
  }

  /// A page drawn before the lock, and tapped after it has begun.
  @Test func aLateYesChangesNoLockThatHasBegun() throws {
    let before = offering(offers[1].change)
    var journey = try #require(Journey(AllPages.list, at: PageID("offer"), before))
    var locked = before
    locked.lock = LockStatus(
      .locked(.init(since: before.now)), span: before.lock.span, apps: 3, unlocksLeft: 3,
      version: 1)
    for button in ["accept", "keep", "skip"] {
      #expect(journey.tap(.tap(button), locked).allSatisfy { $0 == .close }, "\(button)")
    }
  }

  /// Steadier mornings has no line of its own: the page about their mornings answers it, and so
  /// does the question Sunday opens.
  @Test func steadierMorningsCanBeAnswered() throws {
    let now = offering(.steadyMornings(wake: TimeOfDay(7), weekendWake: TimeOfDay(8)))
    let offer = try #require(now.offer)
    var asked = try #require(Journey(AllPages.list, at: PageID("offer"), now))
    #expect(asked.tap(.tap("accept"), now).contains(.send(.plan(.answer(offer.id, yes: true)))))
    let walked = House.walk(from: [PageID("your-mornings")], at: [(now, 40)])
    #expect(walked.sent.contains(.plan(.answer(offer.id, yes: true))))
    #expect(walked.sent.contains(.plan(.answer(offer.id, yes: false))))
  }

  @Test func sundayAndWeekTwelveOpenAPageThatAsks() throws {
    let now = offering(.lockLater(lock))
    var journey = try #require(Journey(AllPages.list, at: PageID("week-12"), now))
    #expect(journey.tap(.tap("change"), now) == [.go(PageID("offer"))])
    journey.go(PageID("offer"), now)
    #expect(journey.page(now)?.main?.id == "accept")
  }

  /// Answered by iPhone's own question, which is no command of the app's. A tap on the page asks.
  private static let answeredByIPhone: Set<String> = ["ask-apple-health", "ask-notifications"]

  /// Every question Home can hold opens a page where a tap records an answer.
  @Test func everyQuestionOnHomeCanBeAnswered() {
    let base: [Snapshot] = [offering(.lockLater(lock))] + Moments.all
    let asked = base.map { (was: Snapshot) -> Snapshot in
      var now = was
      now.facts[FactKey<[PlanQuestion]>("plan.asks")] = Fact(
        [.sooner, .asFarAsItGoes, .keptEightWeeks, .mornings, .unlockedOften], source: .told,
        asOf: now.now)
      now.facts[.lockMoved] = Fact(
        LockMoved(minutes: 30, weeks: 3), source: .told, asOf: now.now)
      return now
    }
    var ill = evening()
    ill.situation = .ill
    let moments = base + asked + [ill]
    for recipe in Recipe.all where recipe.surfaces.contains(.question) {
      var home = holding(recipe, in: moments[0])
      let journey = Journey(AllPages.list, at: .tonight, home)
      guard var journey else { continue }
      #expect(journey.tap(.tap("question"), home) == [.go(recipe.opens)], "\(recipe.id)")
      #expect(recipe.opens != .tonight, "\(recipe.id)")
      if Self.answeredByIPhone.contains(recipe.id) {
        home.allowed = [:]
        journey.go(recipe.opens, home)
        let asks = (journey.page(home)?.taps(at: home.now) ?? []).contains { input in
          var tried = journey
          return tried.tap(input, home).contains {
            if case .ask = $0 { true } else { false }
          }
        }
        #expect(asks, "\(recipe.id)")
        continue
      }
      // On that page, or one it leads straight to.
      let held = moments.map { (now: holding(recipe, in: $0), states: 40) }
      var pages: Set<PageID> = [recipe.opens]
      var sent: [AppCommand] = []
      for _ in 0..<2 where sent.isEmpty {
        var next: Set<PageID> = []
        for feature in AllPages.features {
          let drawn = feature.pages.filter(pages.contains)
          guard !drawn.isEmpty else { continue }
          for moment in held {
            let doors = House.doors(feature, drawn, moment)
            sent += doors.sent
            next.formUnion(doors.asked)
          }
        }
        pages = next
      }
      #expect(!sent.isEmpty, "\(recipe.id) opens \(recipe.opens.rawValue)")
    }
  }
}

/// Another offer has taken the place of the one the page was opened on.
@Suite struct OfferReplacedTests {
  private func replaced(_ now: Snapshot, with change: PlanChange) -> Snapshot {
    var next = now
    next.offer = PlanOffer(id: UUID(), change: change, ends: now.now.addingTimeInterval(3600))
    return next
  }

  private func sends(_ steps: [PageStep]) -> [AppCommand] {
    steps.compactMap { if case .send(let command) = $0 { command } else { nil } }
  }

  private func hours(_ now: Snapshot, weekends: TimeOfDay) -> Snapshot {
    var now = now
    var usual = UsualHours(every: .init(lock: TimeOfDay(23), unlock: TimeOfDay(7)))
    usual.byWeekday[6]?.lock = weekends
    usual.byWeekday[7]?.lock = weekends
    now.usual = usual
    return now
  }

  @Test func sundaysYesIsOnlyForTheOfferItShowed() throws {
    let now = hours(offering(.earlier(lock: TimeOfDay(22, 45))), weekends: TimeOfDay(23))
    var journey = try #require(Journey(AllPages.list, at: PageID("sunday-next"), now))
    #expect(journey.page(now)?.main?.id != "offer")
    let other = replaced(now, with: .earlier(lock: TimeOfDay(22, 30)))
    for choice in ["yes", "keep", "enough"] {
      var tried = journey
      let sent = sends(tried.tap(.choose("change", choice), other))
      #expect(!sent.contains { if case .plan(.answer) = $0 { true } else { false } }, "\(choice)")
    }
    #expect(
      sends(journey.tap(.choose("change", "yes"), now))
        .contains(.plan(.answer(try #require(now.offer).id, yes: true))))
  }

  /// Sunday's own page names one time, so with others the offer's page says it all.
  @Test func sundayHandsOverWhenSomeNightsDiffer() throws {
    let now = hours(offering(.earlier(lock: TimeOfDay(22, 45))), weekends: TimeOfDay(23, 45))
    let journey = try #require(Journey(AllPages.list, at: PageID("sunday-next"), now))
    #expect(journey.page(now)?.main?.id == "offer")
  }

  @Test func yourMorningsAnswersOnlyTheOfferItOpenedOn() throws {
    let now = offering(.steadyMornings(wake: TimeOfDay(7), weekendWake: TimeOfDay(8)))
    let journey = try #require(Journey(AllPages.list, at: PageID("your-mornings"), now))
    let other = replaced(
      now, with: .steadyMornings(wake: TimeOfDay(6), weekendWake: TimeOfDay(9)))
    let inputs: [PageInput] = [.tap("keep"), .choose("wake", "same"), .choose("wake", "hour")]
    for input in inputs {
      var tried = journey
      let sent = sends(tried.tap(input, other))
      #expect(!sent.contains { if case .plan(.answer) = $0 { true } else { false } }, "\(input)")
    }
  }
}
