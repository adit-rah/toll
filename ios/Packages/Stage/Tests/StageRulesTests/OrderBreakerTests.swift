import Foundation
import Pages
import Promises
import Testing

@testable import StageRules

/// Two switches and a choice that are saved, and a way out, answered in any order.
private enum Saved: Feature {
  struct State: Equatable { var number = 0 }

  static let pages = [PageID("saved")]
  static let ids: [SystemQuestion] = [.alarms, .calendar, .health]
  static func start(_ page: PageID, _ now: Snapshot) -> State { State() }
  static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    Page(
      id, .list, title: Phrase("Saved"),
      parts: [
        .rows(
          ids.indices.map {
            Row("\($0)", Phrase("Row \($0)"), end: .toggle(now.allowed[ids[$0]] == true))
          }),
        .steppers([
          Stepper(
            "n", Phrase("Number"), Phrase("\(state.number)"), less: Phrase("Less"),
            more: Phrase("More"), canMore: state.number < 20)
        ]),
      ], others: [PageButton("urgent", Phrase("It’s urgent"))])
  }
  static func tap(_ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot)
    -> [PageStep]
  {
    switch input {
    case .toggle(let id, _): return [.send(.plan(.told(question: id, answers: [])))]
    case .tap("urgent"): return [.send(.lock(.unlock(.urgent)))]
    case .step(_, let by): state.number = min(state.number + by, 20)
    default: break
    }
    return []
  }
}

/// The stage without its drawing: where someone is, what's drawn, and the taps with no answer yet.
private struct Drawn {
  var now = moment(21)
  var journey: Journey
  var between = Between()
  var shown: Shown

  init() throws {
    now.allowed = [:]
    journey = try #require(Journey(FeatureList().adding(Saved.self), at: PageID("saved"), now))
    shown = Shown(
      journey.page(now), now, leaving: Leaving(Movement.step.motion(MoveSettings()), back: false))
  }

  var page: Page? { shown.newest.page }
  var switches: [Bool] {
    guard case .rows(let rows)? = page?.parts.first else { return [] }
    return rows.map { $0.end == .toggle(true) }
  }
  var stepper: Stepper? {
    guard case .steppers(let some)? = page?.parts.last else { return nil }
    return some.first
  }

  mutating func tap(_ input: PageInput) throws -> Int {
    let (newest, read) = shown.newest
    let before = try #require(newest)
    let steps = journey.tap(input, now, drawn: shown.read(by: input))
    let started = between.start(input, steps, at: .now)
    let token = try #require(started)
    let turned = between.tapped(before, input, steps, newest: journey.page(now), token: token)
    shown.draw(turned, between.holds ? read : now)
    return token
  }

  /// True when something was refused.
  mutating func answer(_ token: Int) -> Bool {
    let isRefusal = between.answered(token, newest: journey.page(now))
    if !between.holds { shown.draw(journey.page(now), now) }
    return isRefusal
  }

  /// The page on show goes, and the one that was asked for comes.
  mutating func arrive() -> Bool {
    let comes = shown.arrive()
    if comes { between.forget() }
    return comes
  }
}

/// Taps and answers in every order that a few of them can come in.
@Suite struct OrderBreakerTests {
  private struct Asked {
    let token: Int
    let row: Int
    let on: Bool
    let isRefused: Bool
  }

  @Test func whateverTheOrderEachSwitchShowsTheLastThingAskedAndThenWhatIsTrue() throws {
    var random = SystemRandomNumberGenerator()
    for run in 0..<3000 {
      var stage = try Drawn()
      var waiting: [Asked] = []
      var wanted = [false, false, false]
      for _ in 0..<12 {
        if Bool.random(using: &random) || waiting.isEmpty {
          let row = Int.random(in: 0..<3, using: &random)
          let token = try stage.tap(.toggle("\(row)", !stage.switches[row]))
          wanted[row].toggle()
          #expect(stage.switches == wanted, "run \(run)")
          // Taps are carried out in their order, and a refusal leaves what was.
          waiting.append(
            Asked(
              token: token, row: row, on: wanted[row],
              isRefused: Int.random(in: 0..<6, using: &random) == 0))
          let out = stage.journey.tap(.tap("urgent"), stage.now)
          for _ in 0..<2 {
            let isHeard = stage.between.start(.tap("urgent"), out, at: .now) != nil
            #expect(isHeard)
          }
        } else {
          let one = waiting.removeFirst()
          if !one.isRefused { stage.now.allowed[Saved.ids[one.row]] = one.on }
          let isRefusal = stage.answer(one.token)
          let stands = Saved.ids.map { stage.now.allowed[$0] == true }
          if waiting.isEmpty {
            #expect(!stage.between.holds)
            #expect(isRefusal == (wanted != stands), "run \(run)")
            wanted = stands
          }
          #expect(stage.switches == wanted, "run \(run)")
        }
      }
    }
  }

  /// The lock came while two taps waited. Their answers bring nothing back, and a tap made since is
  /// held until its own.
  @Test func answersFromBeforeTheLockChangeNothingAfterIt() throws {
    var stage = try Drawn()
    let old = [try stage.tap(.toggle("0", true)), try stage.tap(.toggle("1", true))]
    let leaving = Leaving(Movement.set.motion(MoveSettings()), back: false)
    stage.shown.turn(to: stage.journey.page(stage.now), stage.now, leaving: leaving)
    let comes = stage.arrive()
    #expect(comes && !stage.between.holds)
    let new = try stage.tap(.toggle("2", true))
    for token in old {
      let isRefusal = stage.answer(token)
      #expect(!isRefusal && stage.switches == [false, false, true])
    }
    stage.now.allowed[.health] = true
    let isRefusal = stage.answer(new)
    #expect(!isRefusal && stage.switches == [false, false, true])
  }

  /// The lock turned the page and an answer came before the next one was drawn. It comes as it is by
  /// then, and with no answer missing nothing holds it.
  @Test func anAnswerInTheMomentBeforeThePageComesIsOnIt() throws {
    var stage = try Drawn()
    let tap = try stage.tap(.toggle("0", true))
    let leaving = Leaving(Movement.set.motion(MoveSettings()), back: false)
    stage.shown.turn(to: stage.journey.page(stage.now), stage.now, leaving: leaving)
    let late = try stage.tap(.toggle("1", true))
    stage.now.allowed[.alarms] = true
    _ = stage.answer(tap)
    let comes = stage.arrive()
    #expect(comes && stage.shown.visit == 1)
    stage.now.allowed[.calendar] = true
    _ = stage.answer(late)
    #expect(stage.switches == [true, true, false] && !stage.between.holds)
  }

  /// + is held while a switch waits for its answer.
  @Test func aHeldStepperGoesOnWhileThePageWaits() throws {
    var stage = try Drawn()
    let first = try stage.tap(.toggle("0", true))
    for number in 1...20 {
      let token = try stage.tap(.step("n", 1))
      _ = stage.answer(token)
      #expect(stage.stepper?.value.text == "\(number)")
      #expect(stage.stepper?.canMore == (number < 20))
      #expect(stage.between.holds)
    }
    stage.now.allowed[.alarms] = true
    let isRefusal = stage.answer(first)
    #expect(!isRefusal && !stage.between.holds)
    #expect(stage.stepper?.value.text == "20")
    #expect(stage.switches == [true, false, false])
  }

  /// However long it's held, it goes one step at a time, and a tap on the other sign is a tap.
  @Test func theLiftIsNoStepWhereverInTheHoldItComes() {
    for lift in stride(from: 0.05, to: 4, by: 0.013) {
      var (held, now, steps) = (HeldStep(), 0.0, 0)
      while now + HeldStep.wait(after: now) < lift {
        now += HeldStep.wait(after: now)
        held.stepped(on: "+", at: now)
        steps += 1
      }
      var other = held
      let isOther = other.isTap(on: "-", at: lift)
      let isTap = held.isTap(on: "+", at: lift)
      let isNext = held.isTap(on: "+", at: lift + 0.25)
      #expect(isOther && isTap == (steps == 0) && isNext, "\(lift)")
    }
  }

  /// Pages asked for, drawn again and come, in any order: what comes is always the last one asked for
  /// as it is by then, and once it has come nothing waits.
  @Test func theLastPageAskedForAlwaysComes() {
    var random = SystemRandomNumberGenerator()
    let now = moment(21)
    let leaving = Leaving(Movement.push.motion(MoveSettings()), back: false)
    func page(_ id: Int, _ title: Int) -> Page {
      Page(PageID("\(id)"), .list, title: Phrase("\(title)"))
    }
    for run in 0..<2000 {
      var shown = Shown(page(0, 0), now, leaving: leaving)
      var (at, isOnItsWay, visits) = (0, false, 0)
      for step in 1..<20 {
        let before = shown.page
        switch Int.random(in: 0..<3, using: &random) {
        case 0:
          at += 1
          shown.turn(to: page(at, step), now, leaving: leaving)
          isOnItsWay = true
          #expect(shown.page == before)
        case 1:
          shown.draw(page(at, step), now)
          #expect((shown.page == before) == isOnItsWay)
        default:
          let comes = shown.arrive()
          #expect(comes == isOnItsWay, "run \(run)")
          if comes { visits += 1 }
          isOnItsWay = false
          #expect(shown.page?.id == PageID("\(at)"))
        }
        #expect(shown.newest.page?.id == PageID("\(at)") && shown.visit == visits)
      }
    }
  }
}
