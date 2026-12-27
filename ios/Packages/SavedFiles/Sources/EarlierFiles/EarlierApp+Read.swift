import Foundation
import Promises

extension EarlierApp {
  init(_ file: Raw) {
    let edits = file["pending"].map
    let locks = file["blocks"].list.compactMap(EarlierLock.init)
    // The update ends whatever was locked, so what waited for that is what they want now.
    let wanted = locks.compactMap { lock -> EarlierLock? in
      guard let edit = edits[lock.id] else { return lock }
      if edit["delete"].value != nil { return lock.isNight ? lock : nil }
      return EarlierLock(edit["save"]["_0"]) ?? lock
    }
    let new = edits.compactMap { id, edit in
      locks.contains { $0.id == id } ? nil : EarlierLock(edit["save"]["_0"])
    }.sorted { $0.id < $1.id }
    let night = wanted.first(where: \.isNight)

    isSetUp = file["setupFinishedAt"].date != nil && night != nil
    chosen = Chosen(
      night, (wanted + new).filter { !$0.isNight }, before: Self.minutes(file["gap"]),
      after: Self.minutes(file["after"]))
    if let home = Self.home(file, of: night) {
      chosen.places = [home]
      chosen.rules.onlyAtHome = true
    }

    let supply = locks.first(where: \.isNight).map { file["supplies"][$0.id] }
    spent = supply.flatMap { supply in
      supply["week"].date.map { Spent(count: max(0, supply["spent"].int ?? 0), week: $0) }
    }
    free = FreeNights(file["trial"])
    let turnedOff = file["offs"].list.last { $0["ended"].date == nil && $0["since"].date != nil }
    // The night's own switch has no end, whatever else was off for a while.
    off = night?.isOn == false ? Off(until: nil) : turnedOff.map { Off(until: $0["until"].date) }
  }

  /// Where the night lock worked, when it worked in one place only and they hadn't said to ignore it.
  private static func home(_ file: Raw, of night: EarlierLock?) -> SavedPlace? {
    guard file["location"].text == "places", let id = night?.place else { return nil }
    let waiting = file["pendingPlaces"][id]["save"]["_0"]
    let held = file["places"].list.first { $0["id"].text == id }
    guard let place = waiting.value == nil ? held : waiting,
      let latitude = place["latitude"].number, let longitude = place["longitude"].number
    else { return nil }
    return SavedPlace(
      id: UUID(earlier: id), name: place["name"].text ?? "", latitude: latitude,
      longitude: longitude, meters: place["radiusMeters"].number ?? 150, isHome: true)
  }

  /// It locked some minutes before their sleep and after it.
  private static func minutes(_ side: Raw) -> Int {
    let waiting = side["pending"]
    return max(
      0,
      waiting["grows"]["_0"].int ?? waiting["fixed"]["_0"].int ?? side["minutes"].int ?? 0)
  }
}

/// One of the earlier app's locks, the night's or another.
struct EarlierLock {
  let id: String
  let isNight: Bool
  let name: String
  let isOn: Bool
  /// The id of the place it worked in. Nil is anywhere.
  let place: String?
  let apps: EarlierApp.Apps
  let unlocksAWeek: Int
  let rules: [Rule]

  struct Rule {
    /// Monday is 1 and Sunday 7: the day it starts on.
    let days: Set<Int>
    let start: TimeOfDay
    let end: TimeOfDay

    /// By the day it starts on, 1 is Sunday.
    var weekdays: Set<Int> { Set(days.map { $0 % 7 + 1 }) }

    /// When it locked for these times of sleep. A start moved back past midnight is a day earlier, and
    /// it was never longer than a day less 15 minutes.
    func locking(before: Int, after: Int) -> Rule {
      let length = (end.minutes - start.minutes + 1440) % 1440
      let room = max(0, 1440 - 15 - length)
      let lead = min(before, room)
      let from = start.adding(-lead)
      return Rule(
        days: from.minutes > start.minutes ? Set(days.map { ($0 + 5) % 7 + 1 }) : days,
        start: from, end: end.adding(min(after, room - lead)))
    }
  }

  init?(_ lock: Raw) {
    guard let id = lock["id"].text else { return nil }
    let rules = lock["schedule"]["rules"].list.compactMap { rule -> Rule? in
      let days = Set(rule["days"].list.compactMap(\.int).filter((1...7).contains))
      guard let start = rule["window"]["start"].time, let end = rule["window"]["end"].time,
        start != end, !days.isEmpty
      else { return nil }
      return Rule(days: days, start: start, end: end)
    }
    guard !rules.isEmpty else { return nil }
    self.id = id
    self.rules = rules
    isNight = lock["kind"].text == "sleep"
    name = lock["name"].text ?? ""
    isOn = lock["isOn"].bool ?? true
    place = lock["place"].text
    unlocksAWeek = min(max(lock["pauses"]["weekly"].int ?? 3, 0), 7)
    let categories = lock["categoryCount"].int ?? 0
    let kept = categories > 0 && (lock["keptOpenCount"].int ?? 0) > 0
    apps = EarlierApp.Apps(
      data: lock["apps"].data, count: lock["appCount"].int.map { $0 + categories },
      keptOpen: kept ? lock["keptOpen"].data : nil)
  }

  /// One for each of its times. The first keeps the lock's own.
  var ids: [UUID] {
    rules.indices.map { UUID(earlier: $0 == 0 ? id : "\(id) \($0)") }
  }
}

extension EarlierApp.Chosen {
  init(_ night: EarlierLock?, _ others: [EarlierLock], before: Int, after: Int) {
    var hours: [Int: UsualHours.Hours] = [:]
    for rule in night?.rules ?? [] {
      let kept = rule.locking(before: before, after: after)
      for weekday in kept.weekdays {
        // Before noon belongs to the evening before.
        let evening = kept.start.minutes < 720 ? (weekday + 5) % 7 + 1 : weekday
        hours[evening] = hours[evening] ?? .init(lock: kept.start, unlock: kept.end)
      }
    }
    usual = hours.isEmpty ? nil : UsualHours(byWeekday: hours)
    rules = NightRules(unlocksAWeek: night?.unlocksAWeek ?? 3)
    apps = night?.apps ?? EarlierApp.Apps()
    daytime = others.flatMap { lock in
      zip(lock.ids, lock.rules).map { id, rule in
        DaytimeLock(
          id: id, name: lock.name, weekdays: rule.weekdays, from: rule.start, to: rule.end,
          on: false)
      }
    }
    daytimeApps = Dictionary(
      others.flatMap { lock in lock.ids.map { ($0, lock.apps) } }, uniquingKeysWith: { a, _ in a })
  }
}
