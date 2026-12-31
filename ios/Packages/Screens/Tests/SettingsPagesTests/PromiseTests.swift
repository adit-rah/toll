import Foundation
import LearnPages
import Promises
import StandIns
import Testing

@testable import SettingsPages

/// What the pages say about the lock is the lock's own, and nothing is shown that does nothing yet.
@Suite struct PromiseTests {
  /// The same evening, with the lock's next night moved.
  static func moved(byHours hours: Double, _ now: Snapshot = at(20, 30)) -> Snapshot {
    var now = now
    let span = now.lock.span.map {
      Span(
        lock: $0.lock.addingTimeInterval(hours * 3600),
        unlock: $0.unlock.addingTimeInterval(hours * 3600))
    }
    now.lock = LockStatus(
      now.lock.state, span: span, apps: now.lock.apps, unlocksLeft: now.lock.unlocksLeft,
      version: now.lock.version)
    return now
  }

  @Test func tonightOnlyIsThereOnlyWhenTonightHasALock() {
    func offers(_ now: Snapshot) -> [String] {
      Changes.page(.pause, .init(), now).choices.map(\.id)
    }
    #expect(offers(at(20, 30)) == ["tonight", "week", "open"])
    #expect(offers(at(8, 0)) == ["tonight", "week", "open"])
    // After midnight is still tonight's.
    #expect(offers(Self.moved(byHours: 2)) == ["tonight", "week", "open"])
    // It would skip the lock of another evening.
    #expect(offers(Self.moved(byHours: 24)) == ["week", "open"])
    #expect(offers(Self.moved(byHours: 72)) == ["week", "open"])
  }

  @Test func theReminderSaysATimeOnlyWhenTheLockAgrees() {
    func detail(_ now: Snapshot) -> String? {
      Switches.page(.notifications, .init(), now).rows.first?.detail?.text.plain
    }
    #expect(detail(at(20, 30)) == "11:00 pm")
    #expect(detail(Self.moved(byHours: 1)) == nil)
  }

  @Test func lockedAppsNamesNothingWhileTheLockCantLock() {
    func value(_ state: LockState?) -> String? {
      Settings.page(.settings, .init(), at(20, 30, state: state)).rowLines.first
    }
    #expect(
      value(nil) == "Locked apps / Night, Study" && value(.skipped) == "Locked apps / Night, Study")
    let cant: [LockState] = [
      .broken(.accessOff), .broken(.appsGone), .broken(.timersRefused), .broken(.filesUnusable),
      .notSetUp(.apps), .notSetUp(.access), .paused(.chosen, until: nil),
    ]
    for state in cant { #expect(value(state) == "Locked apps", "\(state)") }
  }

  @Test func someoneIllIsntAskedToKeepALockThatCantLock() {
    for fault in [LockState.Fault.accessOff, .appsGone, .timersRefused, .filesUnusable] {
      let page = Changes.page(.ill, .init(), at(20, 30, state: .broken(fault)))
      #expect(page.buttons == ["OK"], "\(fault)")
    }
    let skipped = Changes.page(.ill, .init(), at(20, 30, state: .skipped))
    #expect(skipped.buttons == ["Keep locking them", "Pause until I’m better"])
  }

  // MARK: What does nothing yet

  @Test func aSwitchThatDoesNothingYetIsntShown() {
    var now = at(20, 30)
    now.own.hideInSettings([.message(.cards), .message(.reminderBeforeLock), .homeScreen])
    let ids = Switches.page(.notifications, .init(), now).rows.map(\.id)
    #expect(ids.count == MessageSwitch.allCases.count - 2)
    #expect(!ids.contains("cards") && !ids.contains("reminderBeforeLock"))
    let settings = Settings.page(.settings, .init(), now).rows.map(\.id)
    #expect(!settings.contains("home") && settings.contains("notifications"))

    now.own.hideInSettings(Set(MessageSwitch.allCases.map(NotYet.message)))
    let none = Settings.page(.settings, .init(), now).rows.map(\.id)
    #expect(none.contains("home") && !none.contains("notifications"))
    #expect(Switches.page(.notifications, .init(), now).rows.isEmpty)
  }

  @Test(arguments: [nil, true, false])
  func nobodyIsToldTheyWillHearOfAFaultWhileNothingSaysSo(_ allowed: Bool?) {
    var now = at(20, 30)
    now.allowed[.notifications] = allowed
    var said: String {
      "\(Settings.page(.canUse, .init(), now))\(Switches.page(.notifications, .init(), now))".plain
    }
    #expect(said.contains("if a lock fails"))
    now.own.hideInSettings([.faultNotes])
    #expect(!said.contains("lock fails"))
    let row = Settings.page(.canUse, .init(), now).rows.first { $0.id == "notifications" }
    #expect(row?.detail?.text == allowed.map { $0 ? "On" : "Off" })
  }

  @Test func aPartOfTheHomeScreenThatNothingShowsIsntListed() {
    var now = at(20, 30)
    now.own.hideInSettings([.homePart(.thisWeek)])
    now.facts[.healthAnswer] = Fact(.clear, source: .told, asOf: now.now)
    #expect(
      Switches.page(.editHome, .init(), now).rows.map(\.id)
        == ["tonight", "lastNight", "tasks", "test", "daytimeLock"])
    // What isn't listed is saved as it was.
    var state = Switches.State()
    _ = Switches.tap(.move("daytimeLock", to: 0), on: .editHome, &state, now)
    #expect(state.home?.order == [.lastNight, .thisWeek, .daytimeLock, .tasks, .test])
    #expect(state.home?.hidden == [.daytimeLock])
  }

  @Test func whatNothingAsksForYetIsntOffered() {
    var now = at(20, 30)
    now.allowed = [:]
    now.own.hideInSettings([.asking(.calendar), .asking(.location)])
    var ids: [String] { Settings.page(.canUse, .init(), now).rows.map(\.id) }
    #expect(!ids.contains("calendar") && !ids.contains("location") && ids.contains("health"))
    // Once iPhone has an answer, there's something to change.
    now.allowed[.location] = true
    #expect(!ids.contains("calendar") && ids.contains("location"))
  }

  @Test func anAlarmThatsOnlyWantedIsNeverSaidToRing() {
    func words(_ now: Snapshot) -> String {
      let pages = [
        Changes.page(.pause, .init(), now), Changes.page(.ill, .init(), now),
        Settings.page(.canUse, .init(), now),
      ]
      return pages.map { "\($0)" }.joined().plain
    }
    var now = at(20, 30).withAlarm
    #expect(words(now).contains("alarm still rings") && words(now).contains("Wakes you at"))
    // The plan still has its line, and iPhone lists none.
    now.facts[.alarmsHeld] = Fact(
      AlarmsHeld(rings: [], trouble: .notSet), source: .told, asOf: now.now)
    #expect(now.plan?.line(.alarm) != nil)
    #expect(!words(now).contains("alarm still rings") && !words(now).contains("Wakes you at"))
  }

  // MARK: The row a build adds

  @Test func anAddedRowComesLastAndOpensWhatItNames() {
    var state = Settings.State()
    var now = at(20, 30)
    let plain = Settings.page(.settings, state, now)
    now.own[.addedRows] = [AddedRow(part: "extra", name: "Something more")]
    let page = Settings.page(.settings, state, now)
    #expect(page.rowLines == plain.rowLines + ["Something more"])
    let sent = Settings.tap(.tap(page.rows.last?.id ?? ""), on: .settings, &state, now)
    guard case .send(.own(let command)) = sent.first else {
      Issue.record("It sent nothing")
      return
    }
    #expect(command.read(as: Bool.self, for: "extra") == true)
  }
}

/// Added after someone tried to catch the pages out.
@Suite struct CaughtTests {
  @Test func onlyAfterAYesIsAnyoneToldTheyWillHear() {
    func notes(_ allowed: Bool?) -> String {
      var now = at(20, 30)
      now.allowed[.notifications] = allowed
      return "\(Switches.page(.notifications, .init(), now).parts)"
    }
    #expect(notes(true).contains("you always hear about it"))
    #expect(notes(false).contains("You won’t hear if a lock fails."))
    #expect(!notes(nil).contains("hear"))
  }

  @Test func aSmallCupIsSaidAsTheySaidIt() {
    var now = at(20, 30)
    now.facts = Facts()
    now.own[.told] = [PlanQuestion.coffee.rawValue: ["smallAfterLunch"]]
    #expect(KnownRow.coffee.thing(now)?.value?.text == "A small cup after lunch")
  }

  @Test func goingBackToNormalSaysWhenAppsLockAtOnce() {
    func button(_ hour: Int, _ minute: Int = 0) -> String? {
      var now = at(hour, minute, state: .paused(.ill, until: nil))
      now.situation = [.ill]
      return Changes.page(.ill, .init(), now).buttons.first
    }
    #expect(button(1) == "Go back to normal and lock now")
    #expect(button(20, 30) == "Go back to normal")
    // Too close to the unlock time for the lock to start.
    #expect(button(6, 50) == "Go back to normal")
  }
}
