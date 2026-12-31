import Foundation
import Pages
import Promises
import StandIns
import Testing
import Words

@testable import LockSettingsPages

@Suite struct DayLockTests {
  private let words = LockSettingsWords()

  private func now(_ hour: Int = 18, state: LockState? = nil) -> Snapshot {
    .standIn(People.losesTrack, at: TimeOfDay(hour, 0), state: state)
  }

  private func page(_ id: PageID, _ state: LockSettings.State, _ now: Snapshot) -> Page {
    LockSettings.page(id, state, now)
  }

  private func tap(
    _ input: PageInput, _ id: PageID, _ state: inout LockSettings.State, _ now: Snapshot
  ) -> [PageStep] {
    LockSettings.tap(input, on: id, &state, now)
  }

  private func study(_ now: Snapshot) throws -> (LockSettings.State, DaytimeLock) {
    let lock = try #require(now.daytime.first)
    var state = LockSettings.State()
    _ = tap(.tap(LockSettings.daytimeID(lock)), .lockedApps, &state, now)
    return (state, lock)
  }

  private func notes(_ page: Page) -> [String] {
    page.parts.compactMap { if case .note(let said) = $0 { said.text } else { nil } }
  }

  private func rows(_ page: Page) -> [String] {
    page.parts.flatMap { part -> [Row] in if case .rows(let rows) = part { rows } else { [] } }
      .map(\.id)
  }

  @Test func theSavedLockOpensWithItsNameAndEveryRow() throws {
    let now = now()
    let (state, _) = try study(now)
    let edit = page(.daytimeLock, state, now)
    #expect(edit.title?.text == "Study lock")
    #expect(rows(edit) == ["name", "days", "hours", "day-apps", "place", "on"])
    #expect(edit.others.isEmpty)
    #expect(edit.parts.last == .button(PageButton("delete", words.deleteLock)))
    #expect(edit.main?.enabled == true)
  }

  @Test func savingSendsTheWholeLockAndGoesBack() throws {
    let now = now()
    var (state, lock) = try study(now)
    _ = tap(.time("to", .init(16, 0)), .daytimeHours, &state, now)
    lock.to = .init(16, 0)
    #expect(
      tap(.tap("save-day"), .daytimeLock, &state, now)
        == [.send(.lock(.saveDaytime(lock))), .back])
  }

  /// The lock takes an empty choice, and would then lock nothing and say it's on.
  @Test func aLockWithNoAppsCannotBeSaved() throws {
    let now = now()
    var (state, lock) = try study(now)
    _ = tap(.choseApps(lock.id, 0), .daytimeLock, &state, now)
    var empty = now
    empty.lock = .standIn(withNoAppsFor: lock.id, in: now.lock)
    let edit = page(.daytimeLock, state, empty)
    #expect(edit.main?.enabled == false)
    #expect(notes(edit).contains(words.needsApp.text))
    #expect(tap(.tap("save-day"), .daytimeLock, &state, empty).isEmpty)
  }

  @Test func theTooManyPageSaysWhoCanKeepOnlySoMany() {
    let said = page(.daytimeMax, .init(), now()).title?.text
    #expect(said == "\(words.shared.name) can keep 3 lock times.")
  }

  @Test func aNewLockNeedsANameAndADay() {
    let now = now()
    var state = LockSettings.State()
    _ = tap(.tap("add"), .lockedApps, &state, now)
    #expect(page(.daytimeLock, state, now).main?.enabled == false)
    #expect(notes(page(.daytimeLock, state, now)).contains(words.needsName.text))
    _ = tap(.type("name", "Class"), .daytimeName, &state, now)
    #expect(page(.daytimeLock, state, now).main?.enabled == true)
    for day in 2...6 { _ = tap(.choose("days", String(day)), .daytimeDays, &state, now) }
    #expect(notes(page(.daytimeLock, state, now)).contains(words.needsDay.text))
    #expect(tap(.tap("save-day"), .daytimeLock, &state, now).isEmpty)
  }

  @Test(arguments: [
    (TimeOfDay(9, 0), TimeOfDay(9, 10), "A lock needs 15 minutes or more."),
    (TimeOfDay(9, 0), TimeOfDay(8, 0), "A lock can be 14 hours at most."),
    (TimeOfDay(9, 0), TimeOfDay(9, 0), "A lock can be 14 hours at most."),
  ])
  func hoursTheLockWouldRefuseAreSaidFirst(_ from: TimeOfDay, to: TimeOfDay, said: String) throws {
    let now = now()
    var (state, _) = try study(now)
    _ = tap(.time("from", from), .daytimeHours, &state, now)
    _ = tap(.time("to", to), .daytimeHours, &state, now)
    #expect(notes(page(.daytimeLock, state, now)).contains(said))
    #expect(page(.daytimeLock, state, now).main?.enabled == false)
  }

  @Test func aFourthSetOfHoursGetsAPageThatSaysWhy() throws {
    var now = now()
    now.daytime += (10...11).map {
      DaytimeLock(
        id: UUID(), name: "Gym", weekdays: [2], from: .init($0, 0), to: .init($0 + 1, 0))
    }
    var state = LockSettings.State()
    _ = tap(.tap("add"), .lockedApps, &state, now)
    _ = tap(.type("name", "Class"), .daytimeName, &state, now)
    _ = tap(.time("from", .init(13, 0)), .daytimeHours, &state, now)
    #expect(tap(.tap("save-day"), .daytimeLock, &state, now) == [.go(.daytimeMax)])
    #expect(
      page(.daytimeMax, state, now).title?.text.contains("3 lock times") == true)
  }

  @Test func hoursPastMidnightMeetTheNightAndSaySo() throws {
    let now = now()
    var (state, _) = try study(now)
    #expect(!notes(page(.daytimeLock, state, now)).contains(words.meetsNight.text))
    _ = tap(.time("from", .init(22, 0)), .daytimeHours, &state, now)
    _ = tap(.time("to", .init(1, 0)), .daytimeHours, &state, now)
    #expect(notes(page(.daytimeLock, state, now)).contains(words.meetsNight.text))
  }

  @Test func twoAtOnceSayTheyBothHold() {
    let now = now()
    var state = LockSettings.State()
    _ = tap(.tap("add"), .lockedApps, &state, now)
    _ = tap(.type("name", "Class"), .daytimeName, &state, now)
    #expect(notes(page(.daytimeLock, state, now)).contains(words.meets("Study").text))
  }

  @Test(arguments: [
    PageID.daytimeLock, .daytimeName, .daytimeDays, .daytimeHours, .daytimePlace,
  ])
  func aLockThatStartsWhileItsBeingChangedStopsTheChange(_ id: PageID) throws {
    var (state, _) = try study(now())
    let on = now(23, state: .locked(Locked(since: now().now)))
    let shown = page(id, state, on)
    #expect(shown.parts.isEmpty && shown.main == nil && shown.others.isEmpty)
    #expect(shown.lead?.text == words.changeThisAfterUnlock.text)
    #expect(tap(.tap("save-day"), id, &state, on).isEmpty)
    #expect(tap(.tap("delete"), id, &state, on).isEmpty)
  }

  @Test func aPlaceWithoutPermissionSaysTheLockWorksAnywhere() throws {
    var now = now()
    now.places[0].allowed = false
    let (state, _) = try study(now)
    #expect(notes(page(.daytimeLock, state, now)).contains(words.placeNotAllowed.text))
  }

  @Test func deletingCanBeUndoneUntilTheNextNoon() throws {
    var now = now()
    var (state, lock) = try study(now)
    #expect(
      tap(.tap("delete"), .daytimeLock, &state, now)
        == [.send(.lock(.deleteDaytime(lock.id))), .back])
    now.daytime = []
    let undoes = { (page: Page) in
      page.parts.contains { if case .undo = $0 { true } else { false } }
    }
    #expect(undoes(page(.lockedApps, state, now)))
    var later = now
    later.now += 19 * 3600
    #expect(!undoes(page(.lockedApps, state, later)))
    #expect(
      tap(.tap("undo-delete"), .lockedApps, &state, now) == [.send(.lock(.saveDaytime(lock)))])
  }

  @Test func eachLockIsARowWithWhenAndWhereAndItsAppsUnderIt() throws {
    let now = now()
    let parts = page(.lockedApps, .init(), now).parts
    let rows = parts.flatMap { part -> [Row] in
      if case .rows(let rows) = part { rows } else { [] }
    }
    #expect(rows.map(\.name.text) == ["Night", "Study"])
    #expect(rows.allSatisfy { $0.end == .opens(nil) })
    #expect(
      rows.last?.detail?.text.replacingOccurrences(of: "\u{a0}", with: " ")
        == "9:00 am to 5:00 pm, weekdays, at the library")
    let squares = parts.compactMap { part -> Int? in
      if case .appNames(let shown, _, _) = part { shown } else { nil }
    }
    #expect(squares.last == 3)
  }
}

extension LockStatus {
  fileprivate static func standIn(withNoAppsFor id: UUID, in old: LockStatus) -> LockStatus {
    LockStatus(
      old.state, span: old.span, apps: old.apps, unlocksLeft: old.unlocksLeft, version: old.version,
      daytimeApps: old.daytimeApps.merging([id: 0]) { $1 })
  }
}

/// Saved inside its own hours it doesn't lock at once, and the page says so before the save.
@Test func aLockSavedInItsHoursSaysItStartsNextTime() throws {
  func said(at hour: Int) throws -> [String] {
    let now = Snapshot.standIn(People.losesTrack, at: TimeOfDay(hour, 0))
    var state = LockSettings.State()
    let lock = try #require(now.daytime.first)
    _ = LockSettings.tap(.tap(LockSettings.daytimeID(lock)), on: .lockedApps, &state, now)
    _ = LockSettings.tap(.time("to", .init(16, 0)), on: .daytimeHours, &state, now)
    return LockSettings.page(.daytimeLock, state, now).parts.compactMap {
      if case .note(let note) = $0 { note.text } else { nil }
    }
  }
  let line = LockSettingsWords().startsNextTime.text
  #expect(try said(at: 14).contains(line))
  #expect(try !said(at: 18).contains(line))
}

/// The reason "Save lock" is off is the last thing over it.
@Test func whyItCantBeSavedIsRightAboveTheButton() {
  let now = Snapshot.standIn(People.losesTrack, at: TimeOfDay(18, 20))
  let shown = LockSettings.page(.daytimeLock, LockSettings.State(), now)
  #expect(shown.main?.enabled == false)
  #expect(shown.parts.last == .note(LockSettingsWords().needsName))
}
