import Foundation
import Promises
import Words

/// The pages where something is changed.
extension LockSettings {
  static func times(_ group: Group, _ state: State, _ now: Snapshot, _ words: LockSettingsWords)
    -> Page
  {
    let id: PageID = group == .weekend ? .weekendTimes : .lockTimes
    let title = group == .weekend ? words.weekendTimes : words.whenToLock
    let new = draft(group, state, now)
    let changed = state.drafts[group] != nil && new != hours(group, now.usual)
    let save = PageButton("save", words.shared.save, .main)
    // Half asleep is no time to set times. What was already changed can still be saved.
    if now.lock.isNight {
      return Page(
        id, .list, wayOut: .back, title: title,
        lead: changed ? words.startsTomorrow : words.changeAfterUnlock,
        main: changed ? save : nil)
    }
    var parts: [Part] = []
    if group == .weeknights, let planned = plannedLock(now) {
      let at = Format.time(planned)
      parts.append(
        .choices(
          id: "how",
          [
            Choice("before", words.beforeSleep, detail: words.nowAsks(at)),
            Choice("by-hand", words.atATime, detail: words.staysTheSame),
          ], chosen: [new.byHand ? "by-hand" : "before"], many: false))
    }
    parts.append(
      .steppers([
        stepper("lock", words.lock, new.lock, words),
        stepper("unlock", words.unlock, new.unlock, words),
      ]))
    if length(new) > Numbers.longestLockMinutes || length(new) == 0 {
      parts.append(.note(words.longest))
    }
    var others: [PageButton] = []
    if group == .weeknights {
      others = [PageButton("weekend", words.weekendDiffers, .outline)]
    }
    return Page(
      id, .list, wayOut: .back, title: title, parts: parts, main: save, others: others)
  }

  private static func stepper(
    _ id: String, _ name: Phrase, _ time: TimeOfDay, _ words: LockSettingsWords
  ) -> Stepper {
    Stepper(
      id, name, Phrase(Format.time(time)), less: words.earlier, more: words.laterButton)
  }

  static func sleepInDay(_ state: State, _ now: Snapshot, _ words: LockSettingsWords) -> Page {
    let new = draft(state.asking, state, now)
    let choices = [Choice("yes", words.shared.yes), Choice("no", words.shared.no)]
    let lead =
      now.lock.isNight
      ? words.startsTomorrow : words.wouldLock(Format.time(new.lock), to: Format.time(new.unlock))
    return Page(
      .sleepDayTimes, .list, wayOut: .back, title: words.sleepInDay, lead: lead,
      parts: [.choices(id: "day", choices, chosen: [], many: false)])
  }

  private static let limits: [Int?] = [1, 3, 5, nil]

  private static func chosenLimit(_ state: State, _ now: Snapshot) -> Int? {
    switch state.unlocks {
    case .some(let chosen): chosen
    case nil: now.rules.unlocksAWeek
    }
  }

  static func unlocks(_ state: State, _ now: Snapshot, _ words: LockSettingsWords) -> Page {
    // A new limit would count at once, so it can't be raised from inside a lock.
    if now.lock.isNight {
      return Page(
        .unlocks, .list, wayOut: .back, title: words.howMany, lead: words.unlocksAfterUnlock)
    }
    let choices = limits.map { limit in
      Choice(
        limit.map(String.init) ?? "none",
        limit.map { Phrase(String($0)) } ?? words.noLimit)
    }
    let chosen = chosenLimit(state, now).map(String.init) ?? "none"
    return Page(
      .unlocks, .list, wayOut: .back, title: words.howMany, lead: words.urgentIsFree,
      parts: [.choices(id: "unlocks", choices, chosen: [chosen], many: false)],
      main: PageButton("save", words.shared.save, .main))
  }

  static func saveUnlocks(_ state: State, _ now: Snapshot) -> [PageStep] {
    guard !now.lock.isNight else { return [.back] }
    let rules = NightRules(
      unlocksAWeek: chosenLimit(state, now), onlyAtHome: now.rules.onlyAtHome)
    return [.send(.lock(.setRules(rules))), .back]
  }

  static func alwaysOpen(_ now: Snapshot, _ words: LockSettingsWords) -> Page {
    Page(
      .alwaysOpen, .list, wayOut: .back, title: words.alwaysOpen, lead: words.neverLock,
      parts: now.lock.isNight ? [.note(words.changeTomorrow)] : [],
      main: PageButton("choose-open", words.shared.chooseApps, .main))
  }
}
