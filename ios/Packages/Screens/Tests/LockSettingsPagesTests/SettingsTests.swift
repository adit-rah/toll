import Foundation
import Pages
import Promises
import StandIns
import Testing
import Words

@testable import LockSettingsPages

@Suite struct SettingsTests {
  typealias State = LockSettings.State

  static func at(_ hour: Int, _ minute: Int = 0, state: LockState? = nil) -> Snapshot {
    .standIn(People.losesTrack, at: TimeOfDay(hour, minute), state: state)
  }

  static func page(_ id: PageID, _ now: Snapshot, _ state: State = State()) -> Page {
    LockSettings.page(id, state, now)
  }

  static func tap(_ input: PageInput, on id: PageID, _ state: inout State, _ now: Snapshot)
    -> [PageStep]
  {
    LockSettings.tap(input, on: id, &state, now)
  }

  static func locked() -> Snapshot {
    at(1, 0, state: .locked(Locked(since: at(23, 10).now)))
  }

  static func saved(_ steps: [PageStep]) -> UsualHours? {
    for case .send(.lock(.setUsual(let hours))) in steps { return hours }
    return nil
  }

  @Test func nothingIsWrongWithAnySentence() {
    #expect(WordCheck.findings(in: LockSettingsWords.self) == [])
  }

  @Test func theNightLockSaysWhenAndKeepsUrgentOpen() {
    let page = Self.page(.nightLock, Self.at(18, 20))
    // The rows give the times and the apps, so nothing says them again over them.
    #expect(page.lead == nil)
    let rows = page.parts.flatMap { part -> [Row] in
      if case .rows(let rows) = part { rows } else { [] }
    }
    #expect(
      rows.prefix(3).map(\.name.text) == ["Locks at", "Unlocks at", "Friday and Saturday"])
    #expect(
      rows.first?.detail?.text.replacingOccurrences(of: "\u{a0}", with: " ")
        == "30 min before you sleep")
    let reminder = rows.first { $0.id == "reminder" }
    guard case .opens(let value?) = reminder?.end else {
      Issue.record("no reminder time")
      return
    }
    #expect(value.text.replacingOccurrences(of: "\u{a0}", with: " ").hasSuffix("min before"))
    let last = page.parts.last
    guard case .note(let note) = last else {
      Issue.record("no note")
      return
    }
    #expect(note.text.hasPrefix("“It’s urgent” always works, even after 3"))
  }

  @Test func savingNewTimesSendsThemOnce() {
    var state = State()
    let now = Self.at(18, 20)
    #expect(Self.tap(.time("lock", TimeOfDay(23, 5)), on: .lockTimes, &state, now) == [])
    let steps = Self.tap(.tap("save"), on: .lockTimes, &state, now)
    #expect(steps.last == .back)
    let hours = Self.saved(steps)
    #expect(hours?.byWeekday[2]?.lock == TimeOfDay(23, 5))
    #expect(hours?.byWeekday[2]?.byHand == true)
    #expect(hours?.byWeekday[7]?.lock == TimeOfDay(23, 5))
  }

  @Test func theWeekendHasTimesOfItsOwn() {
    var state = State()
    let now = Self.at(18, 20)
    _ = Self.tap(.time("lock", TimeOfDay(23, 15)), on: .lockTimes, &state, now)
    _ = Self.tap(.time("unlock", TimeOfDay(7, 5)), on: .weekendTimes, &state, now)
    let hours = Self.saved(Self.tap(.tap("save"), on: .weekendTimes, &state, now))
    // What was being changed for school nights doesn't leak into the weekend.
    #expect(hours?.byWeekday[6] == .init(lock: TimeOfDay(23, 10), unlock: TimeOfDay(7, 5)))
    #expect(hours?.byWeekday[2]?.unlock == TimeOfDay(7, 0))
  }

  @Test func aLockMovedIntoTheDayAsksFirst() {
    var state = State()
    var now = Self.at(12, 0)
    now.usual = UsualHours(every: .init(lock: TimeOfDay(18, 0), unlock: TimeOfDay(2, 0)))
    _ = Self.tap(.time("lock", TimeOfDay(17, 55)), on: .lockTimes, &state, now)
    #expect(Self.tap(.tap("save"), on: .lockTimes, &state, now) == [.go(.sleepDayTimes)])
    #expect(Self.page(.sleepDayTimes, now, state).title?.text == "Do you usually sleep in the day?")
    #expect(Self.tap(.choose("day", "no"), on: .sleepDayTimes, &state, now) == [.back])
    let steps = Self.tap(.choose("day", "yes"), on: .sleepDayTimes, &state, now)
    #expect(Self.saved(steps)?.byWeekday[1]?.lock == TimeOfDay(17, 55))
    #expect(steps.suffix(2) == [.back, .back])
  }

  @Test func aLockOverFourteenHoursIsntSaved() {
    var state = State()
    var now = Self.at(18, 20)
    now.usual = UsualHours(every: .init(lock: TimeOfDay(19, 0), unlock: TimeOfDay(9, 0)))
    _ = Self.tap(.time("unlock", TimeOfDay(9, 5)), on: .lockTimes, &state, now)
    #expect(Self.tap(.tap("save"), on: .lockTimes, &state, now) == [])
  }

  @Test func duringALockNothingIsChangedAndWhatWasSavedStartsTomorrow() {
    let now = Self.locked()
    var state = State()
    state.drafts[.weeknights] = .init(lock: TimeOfDay(22, 0), unlock: TimeOfDay(7, 0))
    for page in [PageID.lockTimes, .sleepDayTimes, .alwaysOpen] {
      #expect(Self.page(page, now, state).main == nil)
    }
    #expect(Self.page(.lockTimes, now).lead?.text == "You can change the times after apps unlock.")
    #expect(Self.page(.nightLock, now).lead?.text.hasSuffix("Changes start tomorrow.") == true)
    #expect(Self.tap(.leftAlone, on: .nightLock, &state, now) == [.fade])
  }

  @Test func unlocksCantBeRaisedFromInsideALock() {
    var state = State()
    #expect(Self.page(.unlocks, Self.locked()).parts.isEmpty)
    #expect(Self.tap(.tap("save"), on: .unlocks, &state, Self.locked()) == [.back])
    _ = Self.tap(.choose("unlocks", "none"), on: .unlocks, &state, Self.at(18, 20))
    #expect(
      Self.tap(.tap("save"), on: .unlocks, &state, Self.at(18, 20)).first
        == .send(.lock(.setRules(NightRules(unlocksAWeek: nil)))))
  }

  @Test func alwaysOpenAsksIPhoneForTheApps() {
    var state = State()
    let now = Self.at(18, 20)
    // A block, never the white button.
    let page = Self.page(.alwaysOpen, now)
    #expect(page.main == nil)
    #expect(page.others.map(\.label.text) == ["Choose apps"])
    #expect(page.others.map(\.kind) == [.quiet])
    #expect(
      Self.tap(.tap("choose-open"), on: .alwaysOpen, &state, now) == [.ask(.chooseAlwaysOpen)])
  }

  @Test func theVibrationStartsOnTheNoteOffAndBothAreKept() {
    var state = State()
    var now = Self.at(18, 20)
    #expect(LockFeel.vibrates(now.own) && !LockFeel.playsNote(now.own))
    let steps = Self.tap(.toggle("note", true), on: .nightLock, &state, now)
    guard case .send(.own(let command)) = steps.first else {
      Issue.record("nothing sent")
      return
    }
    LockFeel.apply(command, to: &now.own)
    #expect(LockFeel.playsNote(now.own) && LockFeel.vibrates(now.own))
    let switches = Self.page(.nightLock, now).parts.contains { part in
      if case .rows(let rows) = part { rows.contains { $0.end == .toggle(true) } } else { false }
    }
    #expect(switches)
  }
}
