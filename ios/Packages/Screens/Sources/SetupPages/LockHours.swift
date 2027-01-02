import Foundation
import Pages
import Promises
import Words

/// For whoever sets when apps lock. Nothing here says or guesses when they sleep.
extension Setup {
  // MARK: - The pages

  /// Also what the pages about sleep become for them.
  static func lockPage(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    state.daysDiffer ? lockDays(id, state, now) : lockTimes(id, state, now)
  }

  private static func lockTimes(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    var draft = lockDraft(state, now)
    if id == .weekendTimes { draft.weekend = draft.weekend ?? weekendLock(after: draft.week) }
    // Two to a row from the start, so nothing changes its shape as the weekend's come, and all are in sight.
    var parts = [steppers("", draft.week)]
    if let weekend = draft.weekend {
      parts =
        [.heading(words.weeknights)] + parts
        + [.heading(words.weekend), steppers("weekend-", weekend)]
    } else {
      parts.append(differ(words.weekendsDiffer))
    }
    return Page(
      id, .view, wayOut: .back, step: step(2, state), title: words.whenToLock,
      lead: draft.weekend != nil
        ? nil : areExamples(state, now) ? words.examples : words.changeItLater, parts: parts,
      main: PageButton("use", shared.useTheseTimes, .main),
      others: draft.weekend == nil ? [] : [PageButton("same", words.sameEveryDay, .quiet)],
      evening: state.hour(2))
  }

  static func lockDays(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let hours = dayDraft(state, now)
    let rows = evenings(now).compactMap { day in
      hours.byWeekday[day].map {
        Row("evening-\(day)", words.evening(day), end: .opens(words.range($0)))
      }
    }
    let fits = canKeep(hours)
    return Page(
      id, .list, wayOut: .back, step: step(2, state), title: words.whenToLock,
      lead: areExamples(state, now) ? words.examples : nil,
      parts: [.rows(rows)] + (fits ? [] : [.note(words.tooManyTimes(Numbers.lockPatterns))]),
      main: PageButton("use", shared.useTheseTimes, .main, enabled: fits), evening: state.hour(2))
  }

  /// Times that differ in nothing are one to the lock, however many nights have them.
  static func canKeep(_ hours: UsualHours) -> Bool {
    Set(hours.byWeekday.values.map { [$0.lock, $0.unlock] }).count <= Numbers.lockPatterns
  }

  static func lockDay(_ state: State, _ now: Snapshot) -> Page {
    let hours = dayDraft(state, now).byWeekday[state.evening] ?? usualLock
    return Page(
      .lockDay, .view, wayOut: .back, title: words.evening(state.evening),
      parts: [steppers("", hours)], main: PageButton("back", shared.ok, .main),
      evening: state.hour(2))
  }

  /// The week in the order their calendar has it.
  static func evenings(_ now: Snapshot) -> [Int] {
    (0..<7).map { (now.calendar.firstWeekday - 1 + $0) % 7 + 1 }
  }

  private static func steppers(_ id: String, _ hours: UsualHours.Hours) -> Part {
    let around = around(hours)
    return .steppers([
      stepper(id + "lock", words.lock, Phrase(Format.time(hours.lock)), \.asleep, of: around),
      stepper(id + "unlock", words.unlock, Phrase(Format.time(hours.unlock)), \.awake, of: around),
    ])
  }

  // MARK: - The hours

  private static var usualLock: UsualHours.Hours {
    .init(lock: Numbers.asleep.adding(-Numbers.lockBefore), unlock: Numbers.awake)
  }

  /// What they chose here, or the times typed before. Nil when there's neither.
  static func ownHours(_ state: State, _ now: Snapshot) -> UsualHours? {
    if let chosen = state.kept.locks { return chosen }
    // Agreed to as they stood, they change nothing.
    if state.isAgain, !state.kept.finished, let filled = filledIn(now),
      state.kept.week == filled.week, state.kept.weekend == filled.weekend
    {
      return nil
    }
    return state.kept.week.map { week in
      let typed = Draft(week: week, weekend: state.kept.weekend)
      let known = locks(for: typed, bed: nil, now)
      return UsualHours(weeknights: known.week, weekend: known.weekend ?? known.week)
    }
  }

  /// Nobody said them and nothing was found.
  private static func areExamples(_ state: State, _ now: Snapshot) -> Bool {
    state.kept.locks == nil && state.kept.week == nil && LockTimes(now) == nil
  }

  /// What a page starts from. After setup the lock knows best: its times may have changed elsewhere.
  private static func lockHours(_ state: State, _ now: Snapshot) -> UsualHours {
    if !state.kept.finished, let own = ownHours(state, now) { return own }
    if let usual = now.usual, !usual.byWeekday.isEmpty { return usual }
    let known = LockTimes(now.plan) ?? LockTimes(week: usualLock)
    return UsualHours(weeknights: known.week, weekend: known.weekend ?? known.week)
  }

  static func lockDraft(_ state: State, _ now: Snapshot) -> LockTimes {
    if let draft = state.lockDraft { return draft }
    let hours = lockHours(state, now)
    let week = hours.byWeekday[2] ?? usualLock
    return LockTimes(week: week, weekend: hours.byWeekday[6])
  }

  static func dayDraft(_ state: State, _ now: Snapshot) -> UsualHours {
    state.dayDraft ?? lockHours(state, now)
  }

  static func moveLock(_ id: String, by minutes: Int, _ state: inout State, _ now: Snapshot) {
    let isUnlock = id.hasSuffix("unlock")
    if state.daysDiffer {
      var hours = dayDraft(state, now)
      let shown = hours.byWeekday[state.evening] ?? usualLock
      hours.byWeekday[state.evening] = moved(shown, isUnlock, by: minutes)
      state.dayDraft = hours
      return
    }
    var draft = lockDraft(state, now)
    if id.hasPrefix("weekend") {
      draft.weekend = moved(
        draft.weekend ?? weekendLock(after: draft.week), isUnlock, by: minutes)
    } else {
      draft.week = moved(draft.week, isUnlock, by: minutes)
    }
    state.lockDraft = draft
  }

  /// The lock can be as long as it would be around the longest sleep, and no longer.
  private static func around(_ hours: UsualHours.Hours) -> SleepTimes {
    SleepTimes(asleep: hours.lock.adding(Numbers.lockBefore), awake: hours.unlock)
  }

  private static func moved(_ hours: UsualHours.Hours, _ isUnlock: Bool, by minutes: Int)
    -> UsualHours.Hours
  {
    guard let next = around(hours).moving(isUnlock ? \.awake : \.asleep, by: minutes) else {
      return hours
    }
    return .init(lock: next.asleep.adding(-Numbers.lockBefore), unlock: next.awake)
  }

  static func setWeekendLock(_ differs: Bool, _ state: inout State, _ now: Snapshot) {
    var draft = lockDraft(state, now)
    draft.weekend = differs ? weekendLock(after: draft.week) : nil
    state.lockDraft = draft
  }

  /// A weekend to start from: later, as most are.
  private static func weekendLock(after week: UsualHours.Hours) -> UsualHours.Hours {
    .init(
      lock: week.lock.adding(Numbers.weekendAsleepLater),
      unlock: week.unlock.adding(Numbers.weekendAwakeLater))
  }

  static func useLocks(_ state: inout State, _ now: Snapshot) {
    defer {
      (state.lockDraft, state.dayDraft) = (nil, nil)
      state.agreedToTimes = true
      // What's the lock's already isn't theirs to send: it may change elsewhere before "Start".
      if state.isAgain, let usual = now.usual, state.kept.locks?.isSame(as: usual) == true {
        state.kept.locks = nil
      }
    }
    if state.isAgain, state.lockDraft == nil, state.dayDraft == nil {
      // Untouched, so every evening keeps its own.
      state.kept.locks = lockHours(state, now)
    } else if state.daysDiffer {
      state.kept.locks = dayDraft(state, now)
    } else {
      let draft = lockDraft(state, now)
      state.kept.locks = UsualHours(weeknights: draft.week, weekend: draft.weekend ?? draft.week)
    }
  }

  /// For whoever takes "just the lock" back: their plan follows their sleep again.
  static func takeBackLocks(_ state: inout State) -> [PageStep] {
    guard state.kept.sentLocks, !state.choosesLock else { return [] }
    (state.kept.sentLocks, state.kept.locks) = (false, nil)
    if state.kept.week != nil { return typedTimes(&state) }
    return [.send(.plan(.lockTimes(UsualHours(byWeekday: [:]))))]
  }
}
