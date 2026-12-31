import Foundation
import Pages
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
    // Grey, with a note saying why, rather than a button that does nothing.
    let fits = (Numbers.shortestLockMinutes...Numbers.longestLockMinutes).contains(length(new))
    let save = PageButton("save", words.shared.save, .main, enabled: fits)
    // New times can't be taken back before morning, so none are saved after the lock time.
    if now.lock.isNight {
      return Page(id, .list, wayOut: .back, title: title, lead: words.changeAfterUnlock)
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
    parts.append(.heading(words.lock))
    parts.append(.timePicker(id: "lock", name: words.lockTime, value: new.lock))
    parts.append(.heading(words.unlock))
    parts.append(.timePicker(id: "unlock", name: words.unlockTime, value: new.unlock))
    if length(new) == 0 {
      parts.append(.note(words.sameTimes))
    } else if length(new) > Numbers.longestLockMinutes {
      parts.append(.note(words.longest))
    } else if !fits {
      parts.append(.note(words.shortest))
    }
    var others: [PageButton] = []
    if group == .weeknights {
      others = [PageButton("weekend", words.weekendDiffers, .quiet)]
    }
    return Page(
      id, .list, wayOut: .back, title: title, parts: parts, main: save, others: others)
  }

  static func sleepInDay(_ state: State, _ now: Snapshot, _ words: LockSettingsWords) -> Page {
    if now.lock.isNight {
      return Page(
        .sleepDayTimes, .list, wayOut: .back, title: words.shared.sleepInDayQuestion,
        lead: words.changeAfterUnlock)
    }
    let new = draft(state.asking, state, now)
    let choices = [Choice("yes", words.shared.yes), Choice("no", words.shared.no)]
    return Page(
      .sleepDayTimes, .list, wayOut: .back, title: words.shared.sleepInDayQuestion,
      lead: words.wouldLock(Format.time(new.lock), to: Format.time(new.unlock)),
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
    let night = now.lock.isNight
    return Page(
      .alwaysOpen, .list, wayOut: .back, title: words.alwaysOpen, lead: words.neverLock,
      parts: [
        .appNames(
          shown: Numbers.openSquares, more: nil,
          of: .alwaysOpen(none: words.noneYet, version: now.lock.version))
      ] + (night ? [.note(words.unlocksAfterUnlock)] : []),
      others: night ? [] : [PageButton("choose-open", words.shared.chooseApps, .quiet)])
  }
}
