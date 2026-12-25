import Foundation
import Promises
import ScreenCheck
import StandIns
import Testing

@testable import BadNightPages

let warning = "If you feel sleepy, don’t drive."

/// Every state a lock can be in, by day and by night.
func states(at now: Date) -> [LockState] {
  let then = now.addingTimeInterval(-600)
  let soon = now.addingTimeInterval(300)
  return [
    .notSetUp(.access), .notSetUp(.apps), .notSetUp(.times), .broken(.accessOff),
    .broken(.appsGone), .broken(.timersRefused), .broken(.filesUnusable), .open, .skipped,
    .paused(.ill, until: nil), .paused(.chosen, until: soon), .away, .due,
    .locked(Locked(since: then)), .locked(Locked(since: then, early: true, undoUntil: soon)),
    .locked(Locked(since: then, morning: true)), .overdue(since: then), .waiting(opens: soon),
    .unlocked(.fiveMinutes, locksAgain: soon), .unlocked(.urgent, locksAgain: soon),
  ]
}

func at(
  _ hour: Int, _ minute: Int = 0, _ person: Person = People.losesTrack, state: LockState? = nil,
  slept: Int? = nil, allowed: [SystemQuestion: Bool] = [:]
) -> Snapshot {
  var person = person
  // Everyone here has said "None of these", except those it was a yes for.
  person.isHealthClear = true
  var now = Snapshot.standIn(person, at: TimeOfDay(hour, minute), state: state, allowed: allowed)
  if let slept {
    now.facts[.lastNightMinutes] = Fact(slept, source: .measured(nights: 1), asOf: now.now)
  }
  return now
}

struct WarningTests {
  private func unwarned(_ now: Snapshot) -> [PageID] {
    EveryPage(BadNight.self, at: now).pages.filter { $0.warnings != [warning] }.map(\.id)
  }

  /// Nights of 0 to 5 hours, for each person, on every page a tap can reach.
  @Test(arguments: People.all)
  func everyPageHasItAfterAShortNight(_ person: Person) {
    for hour in [5, 9, 13, 21] {
      for slept in Array(stride(from: 0, to: 300, by: 30)) + [299] {
        for allowed: [SystemQuestion: Bool] in [[:], [.alarms: false]] {
          let found = unwarned(at(hour, 0, person, slept: slept, allowed: allowed))
          #expect(found == [], "\(hour):00, \(slept) min")
        }
      }
    }
  }

  @Test(arguments: People.all)
  func everyPageHasItWhateverTheLockIsDoing(_ person: Person) {
    for hour in [2, 9] {
      for state in states(at: at(hour, 0, person).now) {
        for slept in [0, 299] {
          let found = unwarned(at(hour, 0, person, state: state, slept: slept))
          #expect(found == [], "\(hour):00, \(state), \(slept) min")
        }
      }
    }
  }

  @Test func sayingBadlyIsEnoughWhenNothingWasMeasured() throws {
    let now = at(8)
    #expect(now.facts.value(.lastNightMinutes, at: now.now) == nil)
    var state = BadNight.start(.howSlept, now)
    #expect(BadNight.page(.howSlept, state, now).warnings == [])
    let steps = BadNight.tap(.tap("badly"), on: .howSlept, &state, now)
    #expect(steps.last == .go(.planForToday))
    for page in BadNight.pages { #expect(BadNight.page(page, state, now).warnings == [warning]) }

    // And when they come back later that day.
    var later = Snapshot.standIn(
      People.losesTrack, at: TimeOfDay(13, 20), night: now.night.adding(1, in: now.calendar))
    for case .send(.own(let command)) in steps { _ = later.own.keepRoughDay(command) }
    for page in EveryPage(BadNight.self, at: later).pages { #expect(page.warnings == [warning]) }
    // The day after is another day.
    later.now += 86_400
    #expect(BadNight.page(.howSlept, .init(), later).warnings == [])
  }

  @Test func someoneWhoFallsAsleepInTheDayAlwaysSeesIt() {
    var now = at(9)
    now.facts[.fallsAsleepInDay] = Fact(true, source: .told, asOf: now.now)
    for page in EveryPage(BadNight.self, at: now).pages { #expect(page.warnings == [warning]) }
  }

  @Test func thePlanForTodayHasItEvenWithNothingKnown() {
    var now = at(9)
    now.facts = Facts()
    now.plan = nil
    now.usual = nil
    let page = BadNight.page(.planForToday, .init(), now)
    #expect(page.warnings == [warning])
    #expect(page.read.last == "OK")
  }

  /// Nothing says how long or how well they slept, and nothing touches the lock.
  @Test(arguments: People.all)
  func nobodyIsJudgedAndNothingLocksEarlier(_ person: Person) {
    for slept in [nil, 0, 150, 299, 480] {
      for hour in [7, 9, 13, 21] {
        let all = EveryPage(BadNight.self, at: at(hour, 5, person, slept: slept))
        for step in all.steps {
          if case .send(.lock) = step { Issue.record("\(step)") }
          if case .send(.plan) = step { Issue.record("\(step)") }
        }
        for sentence in all.pages.flatMap(\.sentences) {
          let said = sentence.lowercased()
          for word in ["you slept", "only", "poor", "good night", "great", "score", "should"]
          where said != "only if you want to" { #expect(!said.contains(word), "\(sentence)") }
        }
      }
    }
  }
}
