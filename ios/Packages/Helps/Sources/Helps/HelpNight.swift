import Foundation
import Promises

/// One night, and all that may be known of it here: its times and a few flags. There's no room for
/// anything about friends, places, apps, reasons, health, tasks or anyone else.
public struct HelpNight: Sendable, Equatable {
  public var night: Night
  /// Friday's and Saturday's nights, which are compared only with each other.
  public var weekend: Bool
  /// Minutes after the noon the night starts at.
  public var asleepAt: Int
  public var minutesAsleep: Int
  public var unlockedEarly: Bool?
  /// When the lock came on, in minutes after that noon.
  public var lockedAt: Int?
  /// Before or after the earlier lock they agreed to. Nil when too far from it, or there's none.
  public var afterEarlierLock: Bool?

  public init(
    night: Night, weekend: Bool, asleepAt: Int, minutesAsleep: Int, unlockedEarly: Bool? = nil,
    lockedAt: Int? = nil, afterEarlierLock: Bool? = nil
  ) {
    self.night = night
    self.weekend = weekend
    self.asleepAt = asleepAt
    self.minutesAsleep = minutesAsleep
    self.unlockedEarly = unlockedEarly
    self.lockedAt = lockedAt
    self.afterEarlierLock = afterEarlierLock
  }
}

/// The nights before and after an earlier lock they agreed to.
public struct EarlierLock: Sendable, Equatable {
  public var from: Night
  /// The night they went back, if they did.
  public var until: Night?

  /// The newest one they agreed to.
  public init?(_ history: [PlanEvent], calendar: Calendar) {
    var found: (from: Night, until: Night?)?
    for event in history.sorted(by: { $0.at < $1.at }) {
      guard case .changed(let change) = event.what else { continue }
      let night = Night(containing: event.at, in: calendar)
      switch change {
      case .earlier: found = (night, nil)
      case .goBack, .lockLater:
        if found?.until == nil { found?.until = night }
      default: break
      }
    }
    guard let found else { return nil }
    from = found.from
    until = found.until
  }
}

extension HelpNight {
  private static let weeksEachSide = 42
  private static let settling = 3

  /// Only nights of measured sleep, oldest first. `setAside` are nights that weren't like the others;
  /// so are nights of a pause and nights on another clock than usual.
  public static func all(
    _ days: [SleepDay], records: [NightRecord], earlier: EarlierLock?, setAside: Set<Night>,
    calendar: Calendar
  ) -> [HelpNight] {
    var zones: [String: Calendar] = [:]
    var best: [Night: (length: TimeInterval, day: SleepDay, calendar: Calendar)] = [:]
    for day in days where day.from == .sleep {
      let length = day.wake.timeIntervalSince(day.asleep)
      guard length >= 2 * 3600, length <= 16 * 3600 else { continue }
      if zones[day.zone] == nil, let zone = TimeZone(identifier: day.zone) {
        var there = calendar
        there.timeZone = zone
        zones[day.zone] = there
      }
      guard let there = zones[day.zone] else { continue }
      let night = Night(containing: day.asleep, in: there)
      if let other = best[night], other.length >= length { continue }
      best[night] = (length, day, there)
    }
    let slept = best.sorted { $0.key < $1.key }
    let offsets = slept.map { $0.value.calendar.timeZone.secondsFromGMT(for: $0.value.day.asleep) }
    let zoneNames = slept.map { $0.value.day.zone }
    let home = Dictionary(zoneNames.map { ($0, 1) }, uniquingKeysWith: +)
      .max { ($0.value, $0.key) < ($1.value, $1.key) }?.key
    var away = Set<Night>()
    for (index, one) in slept.enumerated() {
      // A change of the clocks at home isn't travel.
      let moved =
        index > 0 && zoneNames[index] != zoneNames[index - 1]
        && offsets[index] != offsets[index - 1]
      if moved {
        for later in 0..<settling { away.insert(one.key.adding(later, in: calendar)) }
      }
      if let home, let zone = zones[home]?.timeZone,
        zone.secondsFromGMT(for: one.value.day.asleep) != offsets[index]
      {
        away.insert(one.key)
      }
    }
    let kept = Dictionary(records.map { ($0.night, $0) }, uniquingKeysWith: { $1 })
    return slept.compactMap { night, one in
      let record = kept[night]
      guard !setAside.contains(night), !away.contains(night), !paused(record) else { return nil }
      let c = one.calendar.dateComponents([.hour, .minute], from: one.day.asleep)
      return HelpNight(
        night: night, weekend: isWeekend(night), asleepAt: afterNoon(c),
        minutesAsleep: Int(one.length / 60), unlockedEarly: unlockedEarly(record),
        lockedAt: lockedAt(record, one.calendar),
        afterEarlierLock: earlier.flatMap { side(night, $0, calendar) })
    }
  }

  private static func paused(_ record: NightRecord?) -> Bool {
    switch record?.whyNotDue {
    case .paused, .ill, .away, .notAtHome: true
    default: false
    }
  }

  /// Any unlock counts the same: what it was for is never read.
  private static func unlockedEarly(_ record: NightRecord?) -> Bool? {
    guard let record, record.whyNotDue == nil, record.end != .notDue, record.end != .cantTell
    else { return nil }
    return record.unlocks > 0 || record.urgent > 0
  }

  private static func lockedAt(_ record: NightRecord?, _ calendar: Calendar) -> Int? {
    guard let record, record.whyNotDue == nil, let planned = record.planned else { return nil }
    let moved: Int
    switch record.start {
    case .onTime, .firstUse: moved = 0
    case .early(let minutes): moved = -minutes
    case .late(let minutes): moved = minutes
    default: return nil
    }
    return afterNoon(calendar.dateComponents([.hour, .minute], from: planned.lock)) + moved
  }

  private static func afterNoon(_ c: DateComponents) -> Int {
    ((c.hour ?? 0) * 60 + (c.minute ?? 0) + 720) % 1440
  }

  private static func side(_ night: Night, _ earlier: EarlierLock, _ calendar: Calendar) -> Bool? {
    guard night >= earlier.from.adding(-weeksEachSide, in: calendar),
      night < earlier.from.adding(weeksEachSide, in: calendar)
    else { return nil }
    if night < earlier.from { return false }
    return earlier.until.map { night < $0 } == false ? nil : true
  }

  static func isWeekend(_ night: Night) -> Bool {
    var gregorian = Calendar(identifier: .gregorian)
    gregorian.timeZone = .gmt
    let parts = DateComponents(year: night.year, month: night.month, day: night.day, hour: 12)
    guard let date = gregorian.date(from: parts) else { return false }
    let weekday = gregorian.component(.weekday, from: date)
    return weekday == 6 || weekday == 7
  }
}
