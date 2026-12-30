import Foundation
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

/// Taps and answers in every order that a few of them can come in.
@Suite struct OrderBreakerTests {
  private struct Asked {
    let token: Int
    let row: Int
    let on: Bool
    let isRefused: Bool
  }

  private func shown(_ page: Page?) -> [Bool] {
    guard case .rows(let rows)? = page?.parts.first else { return [] }
    return rows.map { $0.end == .toggle(true) }
  }

  @Test func whateverTheOrderEachSwitchShowsTheLastThingAskedAndThenWhatIsTrue() throws {
    var random = SystemRandomNumberGenerator()
    for run in 0..<3000 {
      var now = moment(21)
      now.allowed = [:]
      var journey = try #require(
        Journey(FeatureList().adding(Saved.self), at: PageID("saved"), now))
      var between = Between()
      var waiting: [Asked] = []
      var wanted = [false, false, false]
      var refusals = 0
      for _ in 0..<12 {
        if Bool.random(using: &random) || waiting.isEmpty {
          let row = Int.random(in: 0..<3, using: &random)
          let drawn = try #require(between.page(journey.page(now)))
          let input = PageInput.toggle("\(row)", !shown(drawn)[row])
          let steps = journey.tap(input, now)
          let started = between.start(input, steps, at: .now)
          let token = try #require(started, "run \(run)")
          between.tapped(drawn, input, steps, newest: journey.page(now), token: token)
          wanted[row].toggle()
          #expect(shown(between.page(journey.page(now))) == wanted, "run \(run)")
          // Taps are carried out in their order, and a refusal leaves what was.
          waiting.append(
            Asked(
              token: token, row: row, on: wanted[row],
              isRefused: Int.random(in: 0..<6, using: &random) == 0))
          let out = journey.tap(.tap("urgent"), now)
          for _ in 0..<2 {
            let isHeard = between.start(.tap("urgent"), out, at: .now) != nil
            #expect(isHeard)
          }
        } else {
          let one = waiting.removeFirst()
          if !one.isRefused { now.allowed[Saved.ids[one.row]] = one.on }
          let isRefusal = between.answered(one.token, newest: journey.page(now))
          let stands = Saved.ids.map { now.allowed[$0] == true }
          if waiting.isEmpty {
            #expect(!between.holds)
            #expect(isRefusal == (wanted != stands), "run \(run)")
            if isRefusal { refusals += 1 }
            wanted = stands
          }
          #expect(shown(between.page(journey.page(now))) == wanted, "run \(run)")
        }
      }
      #expect(refusals <= 6)
    }
  }

  /// The lock came while two taps waited. Their answers bring nothing back, and a tap made since is
  /// held until its own.
  @Test func answersFromBeforeTheLockChangeNothingAfterIt() throws {
    var now = moment(21)
    now.allowed = [:]
    var journey = try #require(Journey(FeatureList().adding(Saved.self), at: PageID("saved"), now))
    var between = Between()
    func tap(_ row: Int, _ between: inout Between, _ journey: inout Journey) throws -> Int {
      let drawn = try #require(between.page(journey.page(now)))
      let input = PageInput.toggle("\(row)", true)
      let steps = journey.tap(input, now)
      let started = between.start(input, steps, at: .now)
      let token = try #require(started)
      between.tapped(drawn, input, steps, newest: journey.page(now), token: token)
      return token
    }
    let old = [try tap(0, &between, &journey), try tap(1, &between, &journey)]
    between.forget()
    #expect(!between.holds)
    let new = try tap(2, &between, &journey)
    for token in old {
      let isRefusal = between.answered(token, newest: journey.page(now))
      #expect(!isRefusal)
      #expect(shown(between.page(journey.page(now))) == [false, false, true])
    }
    now.allowed[.health] = true
    let isRefusal = between.answered(new, newest: journey.page(now))
    #expect(!isRefusal)
    #expect(shown(between.page(journey.page(now))) == [false, false, true])
  }

  /// + is held while a switch waits for its answer.
  @Test func aHeldStepperGoesOnWhileThePageWaits() throws {
    var now = moment(21)
    now.allowed = [:]
    var journey = try #require(Journey(FeatureList().adding(Saved.self), at: PageID("saved"), now))
    var between = Between()
    func touch(_ input: PageInput) throws -> Int {
      let drawn = try #require(between.page(journey.page(now)))
      let steps = journey.tap(input, now)
      let started = between.start(input, steps, at: .now)
      let token = try #require(started)
      between.tapped(drawn, input, steps, newest: journey.page(now), token: token)
      return token
    }
    func stepper() -> Stepper? {
      guard case .steppers(let some)? = between.page(journey.page(now))?.parts.last else {
        return nil
      }
      return some.first
    }
    let first = try touch(.toggle("0", true))
    for number in 1...20 {
      let token = try touch(.step("n", 1))
      _ = between.answered(token, newest: journey.page(now))
      #expect(stepper()?.value.text == "\(number)")
      #expect(stepper()?.canMore == (number < 20))
      #expect(between.holds)
    }
    now.allowed[.alarms] = true
    let isRefusal = between.answered(first, newest: journey.page(now))
    #expect(!isRefusal && !between.holds)
    #expect(stepper()?.value.text == "20")
    #expect(shown(between.page(journey.page(now))) == [true, false, false])
  }

  /// However long it's held, it goes one step at a time, and a tap on the other sign is a tap.
  @Test func theLiftIsNoStepWhereverInTheHoldItComes() {
    for lift in stride(from: 0.05, to: 4, by: 0.013) {
      var (held, now, steps) = (HeldStep(), 0.0, 0)
      while now + HeldStep.wait(after: now) < lift {
        now += HeldStep.wait(after: now)
        held.stepped(at: now)
        steps += 1
      }
      #expect(held.isTap(at: lift) == (steps == 0), "\(lift)")
      #expect(held.isTap(at: lift + 0.25))
    }
  }
}
