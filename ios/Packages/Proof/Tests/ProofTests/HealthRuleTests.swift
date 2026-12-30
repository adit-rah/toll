import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import Proof

private func moment(careful: Bool, offer: PlanOffer? = nil) -> Snapshot {
  var person = People.losesTrack
  if careful { person.situation.insert(.healthCaution) }
  var now = Snapshot.standIn(person, at: .init(18, 20), offer: offer)
  if !careful { now.facts[.healthAnswer] = Fact(.notAsked, source: .told, asOf: now.now) }
  return now
}

private func said(_ words: String, _ now: Snapshot) -> [PageRule] {
  let page = Page(
    PageID("made-up.health"), .list, wayOut: .close, title: Phrase("Tonight"),
    parts: [.words(Phrase(words))])
  return look(page, now).map(\.0)
}

private let earlier = PlanOffer(
  id: UUID(), change: .earlier(lock: .init(23, 0)), ends: .distantFuture)

struct HealthRuleTests {
  @Test(arguments: [
    "Take a nap?", "Lock earlier tonight?", "Try a two-week test.",
    "Get up for a while. Go back to bed when you’re sleepy.",
  ])
  func afterYesUnsureOrSkipNoPageSaysIt(words: String) {
    #expect(said(words, moment(careful: true)) == [.healthOffer])
  }

  @Test func beforeAClearNoNoPageOffersAnEarlierLockANapOrATest() {
    #expect(said("Take a nap?", moment(careful: false)) == [.healthOffer])
    #expect(said("Get up for a while.", moment(careful: false)) == [])
    // The plan offers only after a clear no, so a page may say what it was given.
    #expect(said("Lock earlier?", moment(careful: false, offer: earlier)) == [])
  }

  private func faults(_ parts: [Part], _ now: Snapshot) -> [String] {
    healthWords(Page(PageID("made-up.health"), .list, wayOut: .close, parts: parts), now)
  }

  @Test func aSteppersOwnButtonsOfferNothingAndAnEarlierNightBesideThemDoes() {
    let hour = Stepper(
      "lock", Phrase("Lock"), Phrase("11:10 pm"), less: Phrase("Earlier"), more: Phrase("Later"))
    for careful in [true, false] {
      let now = moment(careful: careful)
      #expect(faults([.steppers([hour])], now) == [])
      #expect(
        faults([.steppers([hour]), .words(Phrase("Earlier night"))], now) == ["Earlier night"])
    }
    let limit = Stepper(
      "lock", Phrase("Lock"), Phrase("11:10 pm"), less: Phrase("Earlier"), more: Phrase("Later"),
      canMore: false, why: Phrase("An earlier night would help"))
    #expect(faults([.steppers([limit])], moment(careful: true)) == ["An earlier night would help"])
  }

  @Test func sayingTestsAreOffIsNoOfferAndTurningThemOnIs() {
    let off: [Part] = [
      .words(Phrase("Skip, and turn tests off")), .words(Phrase("Tests are off.")),
    ]
    let careful = moment(careful: true)
    #expect(faults(off, careful) == [])
    #expect(faults(off + [.words(Phrase("Turn tests on"))], careful) == ["Turn tests on"])
    #expect(faults([.words(Phrase("Tests are off now."))], careful).count == 1)
  }

  @Test func onlyTheFactOfAClearNoLetsAPageOfferIt() {
    var now = moment(careful: false)
    for (answer, isFine) in [(HealthAnswer.clear, true), (.notAsked, false), (.careful, false)] {
      now.facts[.healthAnswer] = Fact(answer, source: .told, asOf: now.now)
      #expect(said("Take a nap?", now).isEmpty == isFine)
    }
    var careful = moment(careful: true)
    careful.facts[.healthAnswer] = Fact(.clear, source: .told, asOf: careful.now)
    #expect(said("Take a nap?", careful) == [.healthOffer])
  }

  /// The warning is for everyone. An offer beside it is still caught.
  @Test func theWarningAfterAShortNightIsNoOffer() {
    let warning = "Driving after a bad night can be dangerous. Coffee and naps don’t replace sleep."
    #expect(said(warning, moment(careful: true)) == [])
    #expect(said(warning + " Take a nap?", moment(careful: true)) == [.healthOffer])
  }

  @Test(arguments: [
    "Suggestions and tests stop until then. Your apps still lock.",
    "Suggestions and tests stop until you’re better. Your alarm still rings.",
    "Suggestions and tests stop while you’re away.",
    "Suggestions and tests start again on Sunday, January 3. Your apps still lock.",
    "You nap", "Without an answer, tests and earlier nights stay off.",
  ])
  func sayingWhatStaysOffIsNoOffer(words: String) {
    for careful in [true, false] {
      #expect(said(words, moment(careful: careful)) == [])
      #expect(said(words + " Take a nap?", moment(careful: careful)) == [.healthOffer])
    }
  }

  @Test(arguments: [
    "Daylight in the morning is linked with earlier nights.",
    "An earlier night can give you more sleep.",
  ])
  func whatsKnownIsToldUntilTheQuestionIsAnswered(words: String) {
    #expect(said("Why. " + words, moment(careful: false)) == [])
    #expect(said(words, moment(careful: true)) == [.healthOffer])
    #expect(said(words + " Try an earlier night.", moment(careful: false)) == [.healthOffer])
  }

  @Test func aReworkedSentenceIsJudged() {
    let now = moment(careful: true)
    #expect(said("Suggestions and tests stop until your next nap.", now) == [.healthOffer])
    #expect(said("You nap now", now) == [.healthOffer])
  }

  @Test func aPageWrongOnlyInItsLargeTextIsCaught() {
    func page(_ words: Phrase) -> Page {
      Page(
        PageID("made-up.large"), .list, wayOut: .close, title: Phrase("Locked"),
        parts: [.words(words)])
    }
    let night = Snapshot.standIn(at: .init(1, 30), state: .locked(Locked(since: .distantPast)))
    let clock = page(Phrase("It can wait.", large: "Until 1:21 am."))
    #expect(look(clock, night).map(\.0) == [.noClocks])
    let nap = page(Phrase("Rest.", large: "Take a nap."))
    #expect(look(nap, moment(careful: true)).map(\.0) == [.healthOffer])
  }

  /// A page whose words give nothing away.
  enum Quiet: Feature {
    static let pages = [PageID("quiet")]
    struct State: Equatable {}
    static func start(_ page: PageID, _ now: Snapshot) -> State { State() }
    static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
      Page(
        id, .list, wayOut: .close, title: Phrase("Tonight"),
        main: PageButton("rest", Phrase("Rest"), .main),
        others: [PageButton("yes", Phrase("Yes"))])
    }
    static func tap(_ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot)
      -> [PageStep]
    {
      switch input {
      case .tap("rest"): [.send(.evening(.nap(minutes: 20)))]
      case .tap("yes"): [.send(.plan(.answer(earlier.id, yes: true)))]
      case .leftAlone: [.fade]
      default: []
      }
    }
  }

  @Test func whatAPageDoesIsJudgedToo() {
    func found(_ now: Snapshot) -> [String] {
      Robot(Quiet.self, at: [now], nights: []).faults.filter { $0.hasPrefix("health-") }
    }
    #expect(found(moment(careful: true)).first?.contains("rest") == true)
    #expect(found(moment(careful: false)).first?.contains("rest") == true)
    #expect(found(moment(careful: false, offer: earlier)) == [])
    #expect(healthForbids(.plan(.answer(earlier.id, yes: true)), moment(careful: true)))
  }

  @Test func takingAnAnswerBackIsNoOfferAndGivingOneIs() {
    let now = moment(careful: true)
    for question in ["easyStart", "wantsMore", "test"] {
      #expect(!healthForbids(.plan(.told(question: question, answers: [])), now))
      #expect(healthForbids(.plan(.told(question: question, answers: ["yes"])), now))
    }
  }

  @Test func aMessageThatOffersItIsCaughtAfterAYes() {
    func message(_ title: String, _ topics: Set<Message.Topic>) -> Message {
      Message(
        id: "made-up", rank: .plan, title: Phrase(title),
        shows: .init(start: .distantPast, end: .distantFuture), topics: topics)
    }
    let careful: Situation = [.healthCaution]
    #expect(healthForbids(message("Tonight", [.nap]), careful))
    #expect(healthForbids(message("Get up for a while.", [.sleepTimes]), careful))
    #expect(!healthForbids(message("Tonight", [.nap]), []))
    #expect(!healthForbids(message("Go back", [.goingBack, .planChange]), careful))
  }

  @Test func theWalkSeesEveryoneWithEachSnapshotAnAnswerCanMake() {
    let careful = Moments.all.filter { $0.situation.contains(.healthCaution) }
    #expect(careful.count == 2 * People.all.count)
    let unanswered = Moments.all.filter {
      $0.facts.value(.healthAnswer, at: $0.now) == .notAsked
    }
    #expect(unanswered.count >= People.all.count)
  }
}
