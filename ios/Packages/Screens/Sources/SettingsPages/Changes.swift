import Foundation
import Pages
import Promises
import SetupPages
import Words

/// A pause, being ill and being away: what each does to the lock and the plan, when it ends, and one
/// tap back.
public enum Changes: Feature {
  public static let pages: [PageID] = [.pause, .pausedOpen, .whatsChanged, .ill, .away, .awayDay]

  public struct State: Equatable, Sendable {
    /// The day on the wheel, until it's saved.
    var day: Date?
  }

  static let words = ChangeWords()
  static var shared: SharedWords { SharedWords() }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    switch id {
    case .pausedOpen: pausedOpen(now)
    case .whatsChanged: whatsChanged(now)
    case .ill: ill(now)
    case .away: away(now)
    case .awayDay: awayDay(state, now)
    default: pause(now)
    }
  }

  // MARK: - What a tap does

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    switch input {
    case .choose("pause", "tonight"): return [.send(.lock(.skipTonight)), .go(.tonight)]
    case .choose("pause", "week"):
      return pause(.chosen, until: now.endOfWeeksPause, now, then: .tonight)
    case .choose("pause", _): return pause(.chosen, until: nil, now, then: .pausedOpen)
    case .tap("on"): return [.send(.lock(.resume)), .go(.tonight)]
    case .tap("dont-pause"): return [.send(.lock(.resume)), .back]
    case .tap("setup"): return [.go(Setup.goesOn(now))]
    case .tap("choose-apps"): return [.go(.lockedApps)]
    case .tap("choose-times"): return [.go(.lockTimes)]
    case .choose("why", "time"): return [.go(.lockTimes)]
    case .choose("why", "apps"): return [.go(.lockedApps)]
    case .tap("no-help"), .choose("why", _): return [.go(.tonight)]

    case .leftAlone: return now.lock.isNight ? [.fade] : []

    case .tap("ill"), .choose("changed", "ill"): return [.go(.ill)]
    case .tap("away"), .choose("changed", "away"): return [.go(.away)]
    case .tap("baby"), .choose("changed", "baby"):
      return [.go(now.situation.contains(.newBaby) ? .babyOn : .newBaby)]
    case .tap("hard-time"), .choose("changed", "hard-time"):
      return [.go(now.situation.contains(.hardTime) ? .hardOn : .hardTime)]
    case .tap("shifts"), .choose("changed", "shifts"):
      return [.go(now.situation.contains(.shifts) ? .shiftsOn : .shifts)]
    case .tap("big"), .choose("changed", "big"):
      return [.go(now.situation.contains(.somethingBig) ? .bigOn : .somethingBig)]
    case .tap("ramadan"), .choose("changed", "ramadan"):
      return [.go(now.situation.contains(.ramadan) ? .ramadanOn : .ramadan)]

    case .tap("keep-locking"):
      // Someone who had paused is saying that apps should lock again.
      return [.send(.plan(.set(.ill, true)))] + (now.pause == nil ? [] : [.send(.lock(.resume))])
        + [.go(.tonight)]
    case .tap("until-better"):
      return [.send(.plan(.set(.ill, true)))] + pause(.ill, until: nil, now, then: .pausedOpen)
    case .tap("normal"):
      return (page == .ill ? getBetter(now) : comeBack(now)).map { .send($0) } + [.go(.tonight)]

    case .choose("back", "day"): return goAway(until: now.likelyBack)
    case .choose("back", "other"): return [.go(.awayDay)]
    case .choose("back", _): return goAway(until: nil)
    case .tap("change-day"): return [.go(.awayDay)]
    case .day(_, let day):
      state.day = day
      return []
    case .tap("save"):
      return goAway(until: Night(evening: state.day ?? now.firstDayBack, now.calendar))
    default: return []
    }
  }

  /// While apps are locked it's kept until they unlock, and the page it was asked on says so.
  private static func pause(
    _ reason: PauseReason, until: Date?, _ now: Snapshot, then page: PageID
  ) -> [PageStep] {
    [.send(.lock(.pause(reason, until: until)))] + (now.lock.isNight ? [] : [.go(page)])
  }

  private static func goAway(until night: Night?) -> [PageStep] {
    [.send(.plan(.set(.away, true)))] + own(.back(night)) + [.go(.tonight)]
  }

  static func getBetter(_ now: Snapshot) -> [AppCommand] {
    [.plan(.set(.ill, false))] + (now.pause?.reason == .ill ? [.lock(.resume)] : [])
  }

  static func comeBack(_ now: Snapshot) -> [AppCommand] {
    [.plan(.set(.away, false))] + (now.pause?.reason == .away ? [.lock(.resume)] : [])
      + own(.back(nil)).compactMap { if case .send(let command) = $0 { command } else { nil } }
  }
}

struct Pause: Equatable {
  var reason: PauseReason
  var until: Date?
  /// Asked for while apps were locked: it starts when they unlock.
  var waits: Bool
}

extension Snapshot {
  /// What the lock still needs before it can lock anything.
  var missing: LockState.Missing? {
    if case .notSetUp(let missing) = lock.state { return missing }
    switch lock.outlook {
    case .wontLock(.noApps): return .apps
    case .wontLock(.noTimes): return .times
    default: return nil
    }
  }

  /// Not while something is missing or broken. A pause or a skipped night still leaves a lock to keep.
  var canLock: Bool {
    if Setup.holdsLock(self) { return false }
    return switch lock.outlook {
    case .wontLock(.noApps), .wontLock(.noTimes), .wontLock(.accessOff), .wontLock(.appsGone),
      .wontLock(.timersRefused), .wontLock(.cantTell):
      false
    default: true
    }
  }

  /// Theirs. What setup holds until "Start" is nobody's pause, and nothing here may end it.
  var pause: Pause? {
    if Setup.holdsLock(self) { return nil }
    if case .paused(let reason, let until) = lock.state {
      return Pause(reason: reason, until: until, waits: false)
    }
    if case .pause(let reason, let until) = lock.waiting {
      return Pause(reason: reason, until: until, waits: true)
    }
    return nil
  }

  /// Noon, tomorrow or later. Noon is on the same day whatever the clocks do.
  func noon(daysAhead: Int) -> Date? {
    calendar.date(byAdding: .day, value: daysAhead, to: now).flatMap {
      calendar.date(bySettingHour: 12, minute: 0, second: 0, of: $0)
    }
  }

  var firstDayBack: Date { noon(daysAhead: 1) ?? now }

  /// The first Sunday a week off or more.
  var likelyBack: Night? {
    (Numbers.awayAtLeastDays..<Numbers.awayAtLeastDays + 7).lazy.compactMap { noon(daysAhead: $0) }
      .first { calendar.component(.weekday, from: $0) == Numbers.sunday }
      .map { Night(evening: $0, calendar) }
  }
}

extension Night {
  /// The evening of this day.
  init(evening day: Date, _ calendar: Calendar) {
    let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
    self.init(containing: noon, in: calendar)
  }

  func noon(in calendar: Calendar) -> Date? { date(at: TimeOfDay(12), in: calendar) }
}
