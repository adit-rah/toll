import Pages
import Promises
import StandIns
import Testing

@testable import LockSettingsPages

@Suite struct NightLockRowTests {
  private func rows(_ page: Page) -> [Row] {
    page.parts.flatMap { part -> [Row] in
      if case .rows(let rows) = part { rows } else { [] }
    }
  }

  @Test func theAppsAreOneRowAndTheReminderSaysWhen() throws {
    let now = Snapshot.standIn(People.losesTrack, at: TimeOfDay(18, 20))
    let page = LockSettings.page(.nightLock, LockSettings.State(), now)
    let apps = try #require(rows(page).first { $0.id == "choose-apps" })
    #expect(apps.name.text == "Apps")
    guard case .apps = apps.end else {
      Issue.record("no icons")
      return
    }
    let reminder = try #require(rows(page).first { $0.id == "reminder" })
    guard case .opens(let value) = reminder.end else {
      Issue.record("no arrow")
      return
    }
    #expect((value != nil) == (now.plan?.line(.reminder)?.time != nil))
    #expect(reminder.name.text == "Reminder")
  }
}

@Suite struct AlwaysOpenTests {
  @Test func theAppsThatNeverLockAreShownUnderTheSentence() {
    let now = Snapshot.standIn(People.losesTrack, at: TimeOfDay(18, 20))
    let page = LockSettings.page(.alwaysOpen, LockSettings.State(), now)
    #expect(
      page.parts.contains {
        if case .appNames(_, _, .alwaysOpen(let none, _)) = $0 {
          none.text == "None yet."
        } else {
          false
        }
      })
  }
}
