import Foundation
import HomePages
import Pages
import Promises
import Words

/// One daytime lock: what it is, and what's worth knowing before it's saved.
extension LockSettings {
  static func dayDraft(_ state: State, _ now: Snapshot) -> DayDraft {
    state.day ?? DayDraft(at: now.now)
  }

  static func saved(_ id: UUID, _ now: Snapshot) -> DaytimeLock? {
    now.daytime.first { $0.id == id }
  }

  /// What the lock says wins: a choice made while apps are locked starts later.
  static func apps(of draft: DayDraft, _ now: Snapshot) -> Int {
    now.lock.daytimeApps[draft.id] ?? draft.apps ?? now.lock.apps
  }

  static func problem(of draft: DayDraft, _ now: Snapshot) -> DayDraft.Problem? {
    draft.problem ?? (draft.on && apps(of: draft, now) == 0 ? .noApps : nil)
  }

  /// The lock counts changes that are still waiting, which no page lists.
  static func isOneTooMany(_ draft: DayDraft, _ now: Snapshot) -> Bool {
    if case .refused(.tooManyLockTimes, _) = now.answer(.saveDaytime(draft.lock)) { return true }
    return draft.isOneTooMany(among: now.daytime)
  }

  static func dayLock(_ state: State, _ now: Snapshot, _ words: LockSettingsWords) -> Page {
    let draft = dayDraft(state, now)
    let old = saved(draft.id, now)
    let title = old.map { words.lockNamed($0.name) } ?? words.newLock
    // Also a lock that starts while this one is being changed.
    if now.lock.isNight {
      return Page(
        .daytimeLock, .list, wayOut: .back, title: title, lead: words.changeThisAfterUnlock)
    }
    let apps = apps(of: draft, now)
    var rows = [
      Row("name", words.lockName, end: .opens(draft.name.isEmpty ? nil : Phrase(draft.name))),
      Row("days", words.days, end: .opens(dayNames(draft.weekdays, now, words))),
      Row("hours", words.hours, end: .opens(Phrase(Format.range(draft.from, draft.to)))),
      Row("day-apps", words.apps, end: .opens(Phrase(String(apps)))),
    ]
    // Only when there's one to choose.
    if !now.places.isEmpty || draft.place != nil {
      rows.append(Row("place", words.place, end: .opens(placeName(draft, now, words))))
    }
    rows.append(Row("on", words.on, end: .toggle(draft.on)))
    var parts: [Part] = [.rows(rows)]
    var said = notes(draft, now, words)

    // What can be done is what the lock would take, so no button is offered for it to refuse.
    // "Too many" has its own page, behind the button.
    var canSave = problem(of: draft, now) == nil
    if canSave, case .refused(let why, _) = now.answer(.saveDaytime(draft.lock)),
      why != .tooManyLockTimes
    {
      canSave = false
      said.append(TonightWords().refusal(why))
    }
    var others: [PageButton] = []
    if let old {
      if now.lock.skippedToday.contains(old.id) {
        if let after = now.after(.unskipDaytime(old.id)) {
          let locks = after.daytime.contains { $0.id == old.id }
          let label = locks ? words.lockAfterAll : words.dontSkipToday
          others.append(PageButton("unskip", label, .outline))
        }
      } else if runsLaterToday(old, now), skipsNow(old, now) {
        others.append(PageButton("skip-day", words.skipToday, .outline))
      }
      // Apart from "Save lock", so neither is hit for the other. No question first: "Undo" is after.
      if now.after(.deleteDaytime(old.id)) != nil {
        parts.append(.button(PageButton("delete", words.deleteLock)))
      }
    }
    // Under everything else, so why "Save lock" is off is read right above it.
    parts += said.map { .note($0) }
    return Page(
      .daytimeLock, .list, wayOut: .back, title: title, parts: parts,
      main: PageButton("save-day", words.saveLock, .main, enabled: canSave), others: others)
  }

  private static func notes(
    _ draft: DayDraft, _ now: Snapshot, _ words: LockSettingsWords
  ) -> [Phrase] {
    var notes: [Phrase] = []
    let waits =
      if case .fromMorning = now.answer(.saveDaytime(draft.lock)) { draft.problem == nil } else {
        false
      }
    if waits || now.lock.daytimeWaiting.contains(draft.id) {
      notes.append(words.changesWait)
    } else if startsLater(draft, now) {
      notes.append(words.startsNextTime)
    }
    if let place = now.places.first(where: { $0.id == draft.place }) {
      if !place.allowed {
        notes.append(words.placeNotAllowed)
      } else if place.isThere == false, isInHours(draft.lock, now) {
        notes.append(words.notThere)
      }
    }
    let mine = WeekHours.of(draft.weekdays, from: draft.from, to: draft.to)
    if let usual = now.usual, WeekHours.meet(mine, WeekHours.night(usual)) {
      notes.append(words.meetsNight)
    }
    let other = now.daytime.first {
      $0.id != draft.id && $0.on
        && WeekHours.meet(mine, WeekHours.of($0.weekdays, from: $0.from, to: $0.to))
    }
    if draft.on, let other { notes.append(words.meets(other.name)) }
    // Last, so what stops the save is what's read over the button.
    switch problem(of: draft, now) {
    case .noName: notes.append(words.needsName)
    case .noDays: notes.append(words.needsDay)
    case .tooShort: notes.append(words.needsLonger)
    case .tooLong: notes.append(words.longest)
    case .noApps: notes.append(words.needsApp)
    case nil: break
    }
    return notes
  }

  /// One that's on keeps its hours: a skip then would only start when it's over.
  private static func skipsNow(_ lock: DaytimeLock, _ now: Snapshot) -> Bool {
    if case .done = now.answer(.skipDaytimeToday(lock.id)) { return true }
    return false
  }

  /// Today's hours haven't ended. One that runs past midnight counts from the day it starts.
  private static func runsLaterToday(_ lock: DaytimeLock, _ now: Snapshot) -> Bool {
    let time = now.calendar.dateComponents([.weekday, .hour, .minute], from: now.now)
    let minute = (time.hour ?? 0) * 60 + (time.minute ?? 0)
    guard lock.on, lock.weekdays.contains(time.weekday ?? 0) else { return false }
    return lock.to.minutes < lock.from.minutes || minute < lock.to.minutes
  }

  /// A save inside the lock's own hours doesn't shut anything until they next begin.
  private static func startsLater(_ draft: DayDraft, _ now: Snapshot) -> Bool {
    guard draft.on, draft.problem == nil, isInHours(draft.lock, now),
      !now.lock.daytime.contains(where: { $0.id == draft.id })
    else { return false }
    let after = now.answer(.saveDaytime(draft.lock)).status.daytime
    return !after.contains { $0.id == draft.id }
  }

  static func isInHours(_ lock: DaytimeLock, _ now: Snapshot) -> Bool {
    let time = now.calendar.dateComponents([.weekday, .hour, .minute], from: now.now)
    let at = ((time.weekday ?? 1) - 1) * 1440 + (time.hour ?? 0) * 60 + (time.minute ?? 0)
    return WeekHours.of(lock.weekdays, from: lock.from, to: lock.to).contains { $0.contains(at) }
  }

  static func dayNames(
    _ set: Set<Int>, _ now: Snapshot, _ words: LockSettingsWords
  ) -> Phrase {
    switch set {
    case []: return words.noDays
    case Set(1...7): return words.everyDay
    case [2, 3, 4, 5, 6]: return Phrase(words.weekdays.text.capitalized)
    case [1, 7]: return words.weekends
    default:
      let names = now.calendar.shortStandaloneWeekdaySymbols
      return Phrase(
        week.filter { set.contains($0) }.map { names[$0 - 1] }.joined(separator: ", "))
    }
  }

  /// Monday first, as the nights of the week are counted.
  static let week = [2, 3, 4, 5, 6, 7, 1]

  private static func placeName(
    _ draft: DayDraft, _ now: Snapshot, _ words: LockSettingsWords
  ) -> Phrase {
    guard let id = draft.place else { return words.anywhere }
    if let place = now.places.first(where: { $0.id == id }) { return Phrase(place.name) }
    return words.anywhere
  }
}
