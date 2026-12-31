import Foundation
import Pages
import Promises
import ScreenCheck
import StandIns
import Testing

@testable import SettingsPages

/// The robot again, at the moments only these pages know: something deleted, someone ill or away, and
/// everything there is to know about someone.
@Suite struct RobotTests {
  static let moments: [Snapshot] = {
    let day = at(20, 30).withAlarm
    var full = day
    let measured = Source.measured(nights: 28)
    full.facts[.leavesHome] = Fact(TimeOfDay(8, 20), source: .told, asOf: day.now)
    full.facts[.naps] = Fact(true, source: .told, asOf: day.now)
    full.facts[.weekendsAreTheirs] = Fact(false, source: .told, asOf: day.now)
    full.facts[.bigDay] = Fact(day.night, source: .told, asOf: day.now)
    full.facts[.asleepWeekend] = Fact(TimeOfDay(0, 40), source: measured, asOf: day.now)
    full.facts[.weekendLaterMinutes] = Fact(60, source: measured, asOf: day.now)
    full.facts[.nightsKnown] = Fact(28, source: measured, asOf: day.now)
    full.tell(
      Dictionary(uniqueKeysWithValues: PlanQuestion.allCases.map { ($0, ["yes"]) })
        .merging([.bedTime: ["1410"], .coffee: ["morning"]]) { $1 })
    full.own[.skies] = [.toronto]
    full.own[.nightsCopied] = true
    full.own[.privacyPage] = URL(string: "https://example.invalid/privacy/")
    full.own[.termsPage] = URL(string: "https://example.invalid/terms/")
    full.own[.version] = "2.0"
    full.situation = [.healthCaution, .ill, .away]
    full.own[.back] = Night(year: 2027, month: 1, day: 3)
    full.planHistory = [
      PlanEvent(at: day.now, what: .situation(.ill, true)),
      PlanEvent(at: day.now, what: .situation(.away, true)),
    ]
    let deletings: [(Deletion, Deleting?)] =
      Deletion.allCases.map { ($0, nil) } + [
        (.stillGoing, Deleting(left: [.box], canStartAgain: true)),
        (.stillGoing, Deleting(left: Deleting.Step.allCases, canStartAgain: false)),
      ]
    let deleted = deletings.map { how, deleting in
      var now = day
      (now.deletion, now.own[.deleting]) = (how, deleting)
      return now
    }
    // The same, with apps locked.
    let nights = ([full] + deleted).map { now in
      var night = locked()
      (night.facts, night.own, night.situation) = (now.facts, now.own, now.situation)
      night.deletion = now.deletion
      return night
    }
    var waiting = locked()
    waiting.lock = LockStatus(
      waiting.lock.state, span: waiting.lock.span, apps: 6, unlocksLeft: 3, version: 1,
      waiting: .pause(.ill, until: nil))
    return [day, full] + deleted + nights
      + [waiting, at(20, 30, state: .paused(.chosen, until: nil))]
  }()

  @Test func nothingIsWrongAndTheseAreAllItsDoors() {
    var opens: Set<PageID> = []
    func walk<F: Feature>(_ feature: F.Type) {
      let robot = Robot(feature, at: Self.moments)
      #expect(robot.faults == [], "\(feature)")
      opens.formUnion(robot.opens)
    }
    walk(Settings.self)
    walk(Changes.self)
    walk(WorkedOut.self)
    walk(DeleteAll.self)
    walk(Switches.self)
    walk(About.self)
    let mine = Set(
      Settings.pages + Changes.pages + WorkedOut.pages + DeleteAll.pages + Switches.pages
        + About.pages)
    #expect(
      Set(opens.subtracting(mine).map(\.rawValue)) == [
        "tonight", "locked-apps", "lock-times", "setup", "setup-times", "setup-keeps-up",
        "health-check", "just-the-lock", "alarm-time", "free-time", "windows", "windows-restored",
        "friends-settings",
        "help-with-sleep", "tell-us", "new-baby", "hard-time", "shifts",
        "something-big", "ramadan", "facts-from",
      ])
  }
}
