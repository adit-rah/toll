import Foundation
import Promises
import Testing

@testable import StageRules

/// A page whose switches are read from what's saved, and whose title is the feature's own: half of it
/// is new from the touch, and half from the answer.
private enum Reminders: Feature {
  struct State: Equatable {
    var touched = 0
    var isOpen = false
  }

  static let pages = [PageID("reminders"), PageID("more")]
  static func start(_ page: PageID, _ now: Snapshot) -> State { State() }
  static func isOn(_ id: String, _ now: Snapshot) -> Bool {
    now.allowed[id == "a" ? .alarms : .calendar] == true
  }
  static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let rows = ["a", "b"].map { Row($0, word($0), end: .toggle(isOn($0, now))) }
    return Page(
      id, .list, title: word("Touched \(state.touched)"),
      parts: [.rows(rows)] + (state.isOpen ? [.note(word("More"))] : []))
  }
  static func tap(_ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot)
    -> [PageStep]
  {
    switch input {
    case .toggle(let id, _):
      state.touched += 1
      return [.ask(id == "a" ? .alarms : .calendar)]
    case .tap("open"): state.isOpen = true
    case .tap("more"): return [.go(PageID("more"))]
    default: break
    }
    return []
  }
}

/// The stage, with the taps and the answers in whatever order a test has them.
private struct Stage {
  var journey: Journey
  var now = moment(21)
  var between = Between()
  var tapped = 0

  init() throws {
    now.allowed = [:]
    journey = try #require(
      Journey(FeatureList().adding(Reminders.self), at: PageID("reminders"), now))
  }

  var page: Page? { between.page(journey.page(now)) }

  mutating func tap(_ input: PageInput) throws {
    let drawn = try #require(page)
    let steps = journey.tap(input, now)
    tapped += 1
    between.tapped(drawn, input, steps, newest: journey.page(now), token: tapped)
  }

  var turned: [Bool] {
    guard case .rows(let rows)? = page?.parts.first else { return [] }
    return rows.map { $0.end == .toggle(true) }
  }
}

/// Asks about the plan's offer, and answers the one it's given.
private enum Asks: Feature {
  static let pages = [PageID("asks")]
  static func start(_ page: PageID, _ now: Snapshot) -> Bool { false }
  static func page(_ id: PageID, _ state: Bool, _ now: Snapshot) -> Page {
    Page(id, .list, title: word(now.offer.map { "\($0.id)" } ?? "Nothing"))
  }
  static func tap(_ input: PageInput, on page: PageID, _ state: inout Bool, _ now: Snapshot)
    -> [PageStep]
  {
    now.offer.map { [.go(PageID("\($0.id) \(now.lock.isLocked)"))] } ?? []
  }
}

@Suite struct BetweenTests {
  @Test func aTapAnswersTheOfferThatWasDrawnWhateverThePlanHasByThen() throws {
    var drawn = moment(21)
    let offer = { PlanOffer(id: UUID(), change: .lockSooner(TimeOfDay(23)), ends: .distantFuture) }
    let asked = offer()
    drawn.offer = asked
    var journey = try #require(
      Journey(FeatureList().adding(Asks.self), at: PageID("asks"), drawn))
    for another in [offer(), nil] {
      var fresh = moment(23, state: nightState)
      fresh.offer = another
      // Everything else is as it is now, and so is the page after it.
      let steps = journey.tap(.tap("yes"), fresh, drawn: drawn)
      #expect(steps == [.go(PageID("\(asked.id) \(fresh.lock.isLocked)"))])
      #expect(journey.page(fresh)?.title == word(another.map { "\($0.id)" } ?? "Nothing"))
    }
  }

  @Test func theTouchedPageStaysWithItsSwitchTurnedUntilTheAnswer() throws {
    var stage = try Stage()
    let before = try #require(stage.page)
    try stage.tap(.toggle("a", true))
    #expect(stage.turned == [true, false])
    #expect(stage.page?.title == before.title)
    stage.now.allowed[.alarms] = true
    #expect(stage.page?.title == before.title)
    stage.between.answered(1)
    #expect(stage.page == stage.journey.page(stage.now) && stage.turned == [true, false])
    #expect(stage.page?.title != before.title)
  }

  /// "Try again" waited for the network, and nothing else on the page was new for up to a minute.
  @Test(arguments: [
    AppCommand.friends(.begin), .friends(.invite("A")), .friends(.turnOff), .window(.restore),
  ])
  func whatSomebodyElseAnswersHoldsNoPage(_ asked: AppCommand) throws {
    let page = Page(PageID("a"), .list, title: word("Before"))
    let newer = Page(PageID("a"), .list, title: word("After"))
    var between = Between()
    // Also where it comes with something this iPhone does.
    let steps: [PageStep] = [.send(.friends(.doneWithLink)), .send(asked)]
    between.tapped(page, .tap("a"), steps, newest: newer, token: 1)
    #expect(!between.holds && between.page(newer) == newer)
    between.tapped(page, .tap("a"), [steps[0]], newest: newer, token: 2)
    #expect(between.holds && between.page(newer) == page)
  }

  @Test func whatIsRefusedGoesBack() throws {
    var stage = try Stage()
    try stage.tap(.toggle("a", true))
    stage.now.allowed[.alarms] = false
    let isRefused = stage.between.answered(1, newest: stage.journey.page(stage.now))
    #expect(isRefused && stage.turned == [false, false])
  }

  @Test func onlyARefusalIsOne() throws {
    var stage = try Stage()
    try stage.tap(.toggle("a", true))
    try stage.tap(.toggle("a", false))
    for tap in [1, 2] {
      let isRefused = stage.between.answered(tap, newest: stage.journey.page(stage.now))
      #expect(!isRefused)
    }
  }

  @Test func tapsOnTopOfEachOtherAllShowAndTheLastOneWins() throws {
    var stage = try Stage()
    for (input, turned) in [
      (PageInput.toggle("a", true), [true, false]), (.toggle("b", true), [true, true]),
      (.toggle("a", false), [false, true]), (.toggle("a", true), [true, true]),
    ] {
      try stage.tap(input)
      #expect(stage.turned == turned)
    }
    // Some of it is saved, and the page still shows all of it.
    stage.now.allowed[.calendar] = true
    stage.between.answered(2)
    stage.between.answered(1)
    #expect(stage.turned == [true, true])
    stage.between.answered(3)
    #expect(stage.between.holds)
    stage.now.allowed[.alarms] = true
    stage.between.answered(4)
    #expect(!stage.between.holds && stage.page?.title == word("Touched 4"))
  }

  @Test func whatSendsNothingShowsAtOnce() throws {
    var stage = try Stage()
    try stage.tap(.tap("open"))
    #expect(!stage.between.holds && stage.page?.parts.last == .note(word("More")))
  }

  @Test func whileAnotherWaitsItComesWithTheAnswer() throws {
    var stage = try Stage()
    try stage.tap(.toggle("a", true))
    try stage.tap(.tap("open"))
    #expect(stage.page?.parts.count == 1 && stage.turned == [true, false])
    stage.between.answered(1)
    #expect(stage.page?.parts.count == 2)
  }

  @Test func aPageThatTurnsTurnsAtOnce() throws {
    var stage = try Stage()
    try stage.tap(.toggle("a", true))
    try stage.tap(.tap("more"))
    stage.journey.go(PageID("more"), stage.now)
    #expect(stage.page?.id == PageID("more") && stage.page == stage.journey.page(stage.now))
    // What answers late has nothing more to do with the page on show.
    stage.between.forget()
    try stage.tap(.toggle("b", true))
    stage.between.answered(1)
    #expect(stage.between.holds)
  }

  private func turned(_ part: Part, _ input: PageInput, newest: Part? = nil) -> Part? {
    let steps = [PageStep.send(.plan(.dontWait))]
    var between = Between()
    let touched = page(.list, parts: [.heading(word("Above")), part])
    between.tapped(
      touched, input, steps, newest: page(.list, parts: [newest ?? part]), token: 1)
    return between.page(touched)?.parts.last
  }

  @Test func everyControlTurnsAndKeepsItsPlace() {
    let some = ["x", "y", "z"]
    let plain = some.map { Choice($0, word($0)) }
    #expect(turned(choices(some, chosen: ["x"]), .choose("q", "y")) == choices(some, chosen: ["y"]))
    #expect(
      turned(choices(some, chosen: ["x"], many: true), .choose("q", "y"))
        == choices(some, chosen: ["x", "y"], many: true))
    #expect(
      turned(choices(some, chosen: ["x"], many: true), .choose("q", "x"))
        == choices(some, many: true))
    #expect(turned(choices(some), .choose("other", "y")) == choices(some))
    #expect(
      turned(.segments(id: "s", plain, chosen: "x"), .choose("s", "z"))
        == .segments(id: "s", plain, chosen: "z"))
    #expect(
      turned(.windows(id: "w", [], chosen: nil), .choose("w", "lake"))
        == .windows(id: "w", [], chosen: WindowID(rawValue: "lake")))
    #expect(
      turned(.field(id: "f", value: "a", prompt: word("p"), spoken: false), .type("f", "ab"))
        == .field(id: "f", value: "ab", prompt: word("p"), spoken: false))
    #expect(
      turned(.timePicker(id: "t", name: word("t"), value: TimeOfDay(7)), .time("t", TimeOfDay(8)))
        == .timePicker(id: "t", name: word("t"), value: TimeOfDay(8)))
    let day = Date(timeIntervalSince1970: 0)
    #expect(
      turned(.dayPicker(id: "d", name: word("d"), value: day, from: day), .day("d", day + 9))
        == .dayPicker(id: "d", name: word("d"), value: day + 9, from: day))
    for shape in WindowLook.Shape.allCases {
      #expect(
        turned(.shapes(id: "s", [], chosen: .plain), .choose("s", shape.rawValue))
          == .shapes(id: "s", [], chosen: shape))
    }
    for frame in WindowLook.Frame.allCases {
      #expect(
        turned(.frameColors(id: "c", [], chosen: .night), .choose("c", frame.rawValue))
          == .frameColors(id: "c", [], chosen: frame))
    }
  }

  @Test func rowsTickAndMoveInAGroupToo() {
    func rows(_ ids: String, ticked: String = "") -> [Row] {
      ids.map { Row("\($0)", word("\($0)"), end: .tick(ticked.contains($0))) }
    }
    #expect(
      turned(.group(word("g"), rows("abc")), .toggle("b", true))
        == .group(word("g"), rows("abc", ticked: "b")))
    #expect(turned(.rows(rows("abc")), .move("a", to: 2)) == .rows(rows("bca")))
    #expect(turned(.rows(rows("abc")), .move("a", to: 3)) == .rows(rows("abc")))
  }

  /// Only its feature can say what a number becomes.
  @Test func aStepperShowsItsNewNumberAndNothingElseIsNew() {
    func steppers(_ one: String, _ two: String) -> Part {
      .steppers(
        [("a", one), ("b", two)].map {
          Stepper($0.0, word($0.0), word($0.1), less: word("less"), more: word("more"))
        })
    }
    #expect(
      turned(steppers("1", "1"), .step("a", 1), newest: steppers("2", "2")) == steppers("2", "1"))
    #expect(turned(steppers("1", "1"), .step("a", 1), newest: choices([])) == steppers("1", "1"))
  }
}
