import Foundation
import HomePages
import Pages
import Promises
import Words

/// The night lock's settings, the daytime locks, and the apps that never lock.
public enum LockSettings: Feature {
  public static let pages: [PageID] = [
    .lockedApps, .nightLock, .lockTimes, .weekendTimes, .sleepDayTimes, .unlocks, .alwaysOpen,
    .daytimeLock, .daytimeName, .daytimeDays, .daytimeHours, .daytimePlace, .daytimeMax,
    .onlyAtHome,
  ]

  public struct State: Equatable, Sendable {
    /// Times being changed, until they're saved. The pages here share one state.
    var drafts: [Group: UsualHours.Hours] = [:]
    /// Which times the question about the day is about.
    var asking = Group.weeknights
    var unlocks: Int??
    /// The daytime lock being made or changed.
    var day: DayDraft?
    /// The last one deleted here, for "Undo".
    var deleted: Deleted?
    /// iPhone couldn't say where they are.
    var placeFailed = false
  }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let words = LockSettingsWords()
    return switch id {
    case .nightLock: nightLock(now, words)
    case .lockTimes: times(.weeknights, state, now, words)
    case .weekendTimes: times(.weekend, state, now, words)
    case .sleepDayTimes: sleepInDay(state, now, words)
    case .unlocks: unlocks(state, now, words)
    case .alwaysOpen: alwaysOpen(now, words)
    case .daytimeLock: dayLock(state, now, words)
    case .daytimeName: dayName(state, now, words)
    case .daytimeDays: dayDays(state, now, words)
    case .daytimeHours: dayHours(state, now, words)
    case .daytimePlace: dayPlace(state, now, words)
    case .daytimeMax: tooMany(words)
    case .onlyAtHome: onlyAtHome(state, now, words)
    default: lockedApps(state, now, words)
    }
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    if let steps = dayTap(input, on: page, &state, now) { return steps }
    let group: Group = page == .weekendTimes ? .weekend : .weeknights
    if page == .onlyAtHome, let steps = tapPlaces(input, &state, now) { return steps }
    switch input {
    case .tap("night"): return [.go(.nightLock)]
    case .tap("lock"), .tap("unlock"): return [.go(.lockTimes)]
    case .tap("weekend"): return [.go(.weekendTimes)]
    case .tap("apps"), .tap("choose-apps"): return [.ask(.chooseApps)]
    case .tap("always-open"): return [.go(.alwaysOpen)]
    case .tap("choose-open"): return [.ask(.chooseAlwaysOpen)]
    case .tap("unlocks"): return [.go(.unlocks)]
    case .tap("reminder"): return [.go(.notifications)]
    case .tap("only-at-home"):
      state.placeFailed = false
      return [.go(.onlyAtHome)]
    case .tap("other-ways"): return [.go(.otherWays)]
    case .tap("times"), .tap("urgent"): return []
    case .choose(_, "before"):
      guard let time = plannedLock(now) else { return [] }
      var hours = draft(group, state, now)
      (hours.lock, hours.byHand) = (time, false)
      state.drafts[group] = hours
      return []
    case .choose(_, "by-hand"):
      var hours = draft(group, state, now)
      hours.byHand = true
      state.drafts[group] = hours
      return []
    case .time(let id, let time):
      var hours = draft(group, state, now)
      if id == "lock" {
        (hours.lock, hours.byHand) = (time, true)
      } else {
        hours.unlock = time
      }
      state.drafts[group] = hours
      return []
    case .toggle(let id, let on):
      return LockFeel.step(id, on).map { [$0] } ?? []
    case .choose("unlocks", let count):
      state.unlocks = .some(Int(count))
      return []
    case .choose(_, "yes"):
      let group = state.asking
      let steps = save(group, draft(group, state, now), now)
      state.drafts[group] = nil
      return steps + [.back, .back]
    case .choose(_, "no"): return [.back]
    case .tap("save"):
      if page == .unlocks { return saveUnlocks(state, now) }
      return saveTimes(group, &state, now)
    case .leftAlone: return now.lock.isNight ? [.fade] : []
    default: return []
    }
  }
}

extension PageID {
  public static let lockedApps = PageID("locked-apps")
  public static let weekendTimes = PageID("weekend-times")
  public static let sleepDayTimes = PageID("sleep-day-times")
  public static let unlocks = PageID("unlocks")
  public static let alwaysOpen = PageID("always-open")
  public static let daytimeLock = PageID("daytime-lock")
  public static let daytimeName = PageID("daytime-name")
  public static let daytimeDays = PageID("daytime-days")
  public static let daytimeHours = PageID("daytime-hours")
  public static let daytimePlace = PageID("daytime-place")
  public static let daytimeMax = PageID("daytime-lock-max")
  public static let onlyAtHome = PageID("only-at-home")
  // Other owners' pages.
  static let notifications = PageID("notifications")
  static let otherWays = PageID("other-ways")
}

enum Numbers {
  static let longestLockMinutes = 14 * 60
  static let shortestLockMinutes = 15
  /// The lock's own limits on daytime hours, and on how many are on at once.
  static let daytimePatterns = 3
  static let mostDaytimeLocks = 19
  static let longestName = 24
  static let dayLockHours = 6..<18
  static let appSquares = 4
  /// A lock's card has a line to itself for them.
  static let cardSquares = 6
  /// The ones that never lock, on their own page.
  static let openSquares = 8
}
