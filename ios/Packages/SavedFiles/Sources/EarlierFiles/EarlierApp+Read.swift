import Foundation
import Promises

extension EarlierApp {
  init(_ found: EarlierSteps.Found) {
    let file = Raw(found.object)
    let locks = file["blocks"].list.compactMap(EarlierLock.init)
    let places = file["places"].list
    let knowsPlaces = file["location"].text ?? "places" == "places"
    let margins = Margins(file)
    let home = locks.first(where: \.isNight)?.place

    schema = found.schema
    isNewer = found.isNewer
    isSetUp = file["setupFinishedAt"].date != nil && locks.contains(where: \.isNight)
    chosen = Chosen(
      locks, places, home: home, knowsPlaces: knowsPlaces, before: margins.before.now,
      after: margins.after.now)

    let edits = file["pending"].map
    let moved = file["pendingPlaces"].map
    let changedLocks = locks.compactMap { lock -> EarlierLock? in
      guard let edit = edits[lock.id] else { return lock }
      if edit["delete"].value != nil { return lock.isNight ? lock : nil }
      return EarlierLock(edit["save"]["_0"]) ?? lock
    }
    let new = edits.compactMap { id, edit in
      locks.contains { $0.id == id } ? nil : EarlierLock(edit["save"]["_0"])
    }.sorted { $0.id < $1.id }
    let changedPlaces = places.map { moved[$0["id"].text ?? ""] ?? $0 }
    let later = Chosen(
      changedLocks + new, changedPlaces, home: home, knowsPlaces: knowsPlaces,
      before: margins.before.next, after: margins.after.next)
    self.later = later == chosen ? nil : later
    self.margins = margins

    running = file["runtime"]["active"].map.compactMap { id, end in
      guard let until = end.date, let lock = locks.first(where: { $0.id == id }) else { return nil }
      return Running(daytime: lock.isNight ? nil : lock.ids.first, until: until)
    }.sorted { $0.until < $1.until }

    let door = file["door"]
    let doorLock = door["block"].text
    opened = door["openedAt"].date.flatMap { from in
      door["expiresAt"].date.map { until in
        Opened(
          from: from, until: until,
          isNight: doorLock.map { id in locks.contains { $0.id == id && $0.isNight } } ?? true)
      }
    }

    let supply = locks.first(where: \.isNight).map { file["supplies"][$0.id] }
    spent = supply.flatMap { supply in
      supply["week"].date.map { Spent(count: max(0, supply["spent"].int ?? 0), week: $0) }
    }
    seen = file["presence"].map.compactMap { id, last in
      guard let inside = last["isInside"].bool, let at = last["at"].date else { return nil }
      return Seen(place: UUID(earlier: id), isInside: inside, at: at)
    }.sorted { $0.at < $1.at }
    wantsReminder = found.schema >= 7 && file["headsUp"].bool == true

    if let off = file["offs"].list.last(where: { $0["ended"].date == nil }),
      let since = off["since"].date
    {
      stopped = .turnedOff(since: since, until: off["until"].date)
    } else if let night = locks.first(where: \.isNight), !night.isOn {
      stopped = .turnedOff(since: .distantPast, until: nil)
    } else if file["trial"]["entitled"].bool == false {
      stopped = .ranOut
    } else {
      stopped = nil
    }
  }
}

/// One of the earlier app's locks, the night's or another.
struct EarlierLock {
  let id: String
  let isNight: Bool
  let name: String
  let place: String?
  let isOn: Bool
  let onlyAtPlace: Bool
  let apps: EarlierApp.Apps
  let unlocksAWeek: Int
  let rules: [Rule]

  struct Rule {
    /// Monday is 1 and Sunday 7: the day it starts on.
    let days: Set<Int>
    let start: TimeOfDay
    let end: TimeOfDay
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
    place = lock["place"].text
    isOn = lock["isOn"].bool ?? true
    onlyAtPlace = lock["onlyAtPlace"].bool ?? false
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

  /// By the day it starts on, 1 is Sunday.
  static func weekday(_ day: Int) -> Int { day % 7 + 1 }
}

extension EarlierApp.Chosen {
  init(
    _ locks: [EarlierLock], _ places: [Raw], home: String?, knowsPlaces: Bool, before: Int,
    after: Int
  ) {
    let night = locks.first(where: \.isNight)
    var hours: [Int: UsualHours.Hours] = [:]
    var byDay: [DaytimeLock] = []
    var other: [UUID: EarlierApp.Apps] = [:]
    for rule in night?.rules ?? [] {
      let kept = Margins.hours(rule, before: before, after: after)
      for day in kept.days {
        // Before noon belongs to the evening before.
        let evening = kept.start.minutes < 720 ? (day + 5) % 7 + 1 : day
        let weekday = EarlierLock.weekday(evening)
        hours[weekday] = hours[weekday] ?? .init(lock: kept.start, unlock: kept.end)
      }
    }
    for lock in locks where !lock.isNight {
      let sameApps = lock.apps.data == nil || lock.apps.data == night?.apps.data
      // It was waiting to be allowed to know the place, so it never locked anywhere.
      let waits = lock.place != nil && lock.onlyAtPlace && !knowsPlaces
      for (id, rule) in zip(lock.ids, lock.rules) {
        byDay.append(
          DaytimeLock(
            id: id, name: lock.name, weekdays: Set(rule.days.map(EarlierLock.weekday)),
            from: rule.start, to: rule.end, place: lock.place.map(UUID.init(earlier:)),
            on: lock.isOn && !waits))
        if !sameApps { other[id] = lock.apps }
      }
    }
    usual = hours.isEmpty ? nil : UsualHours(byWeekday: hours)
    rules = NightRules(
      unlocksAWeek: night?.unlocksAWeek ?? 3, onlyAtHome: night?.place != nil && knowsPlaces)
    apps = night?.apps ?? EarlierApp.Apps()
    daytime = byDay
    daytimeApps = other
    self.places = places.compactMap { place in
      guard let id = place["id"].text, let latitude = place["latitude"].number,
        let longitude = place["longitude"].number
      else { return nil }
      return SavedPlace(
        id: UUID(earlier: id), name: place["name"].text ?? "", latitude: latitude,
        longitude: longitude, meters: place["radiusMeters"].number ?? 150, isHome: id == home)
    }
  }
}
