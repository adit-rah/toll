import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import SettingsPages

/// No page promises a lock that isn't coming, or takes a plan that can't be read for none.
@Suite struct OutlookTests {
  static let noLock: [LockState] = [
    .skipped, .away, .broken(.accessOff), .broken(.filesUnusable), .notSetUp(.apps),
    .paused(.chosen, until: nil),
  ]

  @Test func illAndAwayNeverSayAppsStillLockWhenTheyWont() {
    for on in [true, false] {
      for state in Self.noLock {
        var now = at(20, 30, state: state)
        if on { now.situation = [.ill, .away] }
        for id in [PageID.ill, .away] {
          let page = Changes.page(id, .init(), now)
          #expect(page.lead?.text.contains("still lock") != true, "\(id) \(state)")
        }
      }
    }
    var now = at(20, 30)
    now.situation = [.ill]
    #expect(Changes.page(.ill, .init(), now).lead?.text.contains("Your apps still lock.") == true)
  }

  @Test func withNothingSetToLockPauseOpensWhatsMissing() {
    func opens(_ missing: LockState.Missing) -> [PageStep] {
      let now = at(20, 30, state: .notSetUp(missing))
      var state = Changes.start(.pause, now)
      let button = Changes.page(.pause, state, now).main?.id ?? ""
      return Changes.tap(.tap(button), on: .pause, &state, now)
    }
    #expect(opens(.apps) == [.go(.lockedApps)])
    #expect(opens(.access) == [.go(.lockedApps)])
    #expect(opens(.times) == [.go(.lockTimes)])
    // Someone ill isn't asked about a lock they don't have.
    let ill = Changes.page(.ill, .init(), at(20, 30, state: .notSetUp(.times)))
    #expect(ill.title?.text == "You’re ill." && ill.buttons == ["OK"])
  }

  @Test func theReminderHasNoTimeWhenNothingWillLock() {
    func reminder(_ state: LockState?) -> String? {
      Switches.page(.notifications, .init(), at(20, 30, state: state)).rows.first?.detail?.text
    }
    #expect(reminder(nil)?.contains("pm") == true)
    for state in Self.noLock { #expect(reminder(state)?.contains("pm") != true, "\(state)") }
  }

  @Test func aPlanThatCantBeReadIsntSaidToBeEmpty() {
    func health(_ state: PlanState) -> String? {
      var now = at(20, 30)
      now.planState = state
      return Settings.page(.canUse, .init(), now).rows.first { $0.id == "health" }?.detail?.text
    }
    #expect(health(.reading) == nil && health(.unreadable) == nil)
    #expect(health(.notMade)?.hasPrefix("Nothing found") == true)
  }

  /// A switch for something they can't have is an offer.
  @Test func theTestsRowComesOnlyAfterAClearNo() {
    func shows(_ answer: HealthAnswer?, caution: Bool = false) -> Bool {
      var now = at(20, 30)
      now.facts[.healthAnswer] = answer.map { Fact($0, source: .told, asOf: now.now) }
      now.facts[.testRunning] = Fact(true, source: .told, asOf: now.now)
      if caution { now.situation.insert(.healthCaution) }
      return Switches.page(.editHome, .init(), now).rows.contains { $0.id == "test" }
    }
    #expect(shows(.clear))
    #expect(!shows(.clear, caution: true))
    #expect(!shows(.careful) && !shows(.notAsked) && !shows(nil))
  }

  @Test func theSignsTheyTickedCanBeSeenAndDeleted() {
    var now = at(20, 30)
    now.facts[.fallsAsleepInDay] = Fact(true, source: .told, asOf: now.now)
    var state = WorkedOut.State()
    func row() -> Row? {
      WorkedOut.page(.workedOut, .init(), now).rows.first { $0.id == "answer-healthSigns" }
    }
    #expect(row() != nil)
    _ = WorkedOut.tap(.tap("answer-healthSigns"), on: .workedOut, &state, now)
    #expect(
      WorkedOut.tap(.tap("delete"), on: .known, &state, now)
        == [
          .send(.plan(.told(question: "healthSigns", answers: []))),
          .send(.plan(.forget(fact: "health.sleepyByDay"))), .back,
        ])
    // Once it's unticked there's nothing left to show.
    now.facts[.fallsAsleepInDay] = Fact(false, source: .told, asOf: now.now)
    #expect(row() == nil)
  }
}
