import Foundation
import Promises

/// The commands that last: times, rules, places and daytime locks. Made while they'd loosen a lock
/// that's on, they're kept and start when it ends.
extension LockBook {
  func isWrong(_ command: LockCommand) -> LockAnswer.Refusal? {
    switch command {
    case .setUsual(let hours):
      let all = hours.byWeekday.values.map { ($0.lock, $0.unlock) }
      if let wrong = isWrong(all) { return wrong }
      return Set(all.map { [$0.0, $0.1] }).count > LockNumbers.nightPatterns
        ? .tooManyLockTimes : nil
    case .saveDaytime(let lock):
      if let wrong = isWrong([(lock.from, lock.to)]) { return wrong }
      var after = self
      for command in later { after.apply(command) }
      after.apply(command)
      let on = after.daytime.filter(\.on)
      return Set(on.map(\.hours)).count > LockNumbers.daytimePatterns
        || on.count >= LockNumbers.shields ? .tooManyLockTimes : nil
    default: return nil
    }
  }

  private func isWrong(_ hours: [(TimeOfDay, TimeOfDay)]) -> LockAnswer.Refusal? {
    for (from, to) in hours {
      let minutes = (to.minutes - from.minutes + 1440) % 1440
      if minutes == 0 || Double(minutes * 60) > LockNumbers.longest { return .tooLong }
      if Double(minutes * 60) < LockNumbers.shortest { return .tooShort }
    }
    return nil
  }

  /// Whether this has to wait for what's locked now.
  func waits(_ command: LockCommand) -> Bool {
    switch command {
    case .setUsual: night != nil
    case .setRules, .savePlace, .deletePlace: isAnythingOn
    case .saveDaytime(let lock): isOn(lock.id)
    case .deleteDaytime(let id), .skipDaytimeToday(let id): isOn(id)
    default: false
    }
  }

  /// This one, with everything someone chose for good taken from another.
  func choosing(as other: LockBook) -> LockBook {
    var book = self
    book.usual = other.usual
    book.rules = other.rules
    book.apps = other.apps
    book.daytime = other.daytime
    book.daytimeApps = other.daytimeApps
    book.places = other.places
    return book
  }

  mutating func applyLater(at now: Date, aLockEnded: Bool) {
    let asked = later
    later = asked.filter { waits($0) }
    // Before a deletion that waited too: it takes the newest apps of its lock along.
    let apps = laterApps
    laterApps = apps.filter { of in of.id.map(isOn) ?? (isAnythingOn && !aLockEnded) }
    for of in apps where !laterApps.contains(of) { use(of.apps, for: of.id) }
    for command in asked where !waits(command) { apply(command) }
  }

  mutating func use(_ apps: AppChoice, for id: UUID?) {
    guard let id else {
      self.apps = apps
      appsReadable = true
      appsVoid = false
      return
    }
    daytimeApps.removeAll { $0.id == id }
    daytimeApps.append(AppsOf(id: id, apps: apps))
    daytimeAppsGone.remove(id)
    daytimeAppsVoid.remove(id)
  }

  mutating func apply(_ command: LockCommand, at now: Date, in calendar: Calendar) {
    switch command {
    case .skipDaytimeToday(let id):
      let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))
      skippedToday.removeAll { $0.id == id }
      skippedToday.append(SkippedToday(id: id, until: tomorrow ?? now + 86_400, isAsked: true))
    case .unskipDaytime(let id):
      later.removeAll { $0 == .skipDaytimeToday(id) }
      skippedToday.removeAll { $0.id == id && $0.isAsked == true }
    default: apply(command)
    }
  }

  private mutating func apply(_ command: LockCommand) {
    switch command {
    case .setUsual(let hours): usual = hours
    case .setRules(let rules): self.rules = rules
    case .saveDaytime(let lock):
      if let index = daytime.firstIndex(where: { $0.id == lock.id }) {
        daytime[index] = lock
      } else {
        daytime.append(lock)
        bringBackApps(of: lock.id)
      }
    case .deleteDaytime(let id):
      // Heard twice, the second one has nothing to put aside.
      guard daytime.contains(where: { $0.id == id }) else { return }
      daytime.removeAll { $0.id == id }
      deletedApps = ownApps(of: id).map { DeletedApps(id: id, apps: $0) }
      daytimeApps.removeAll { $0.id == id }
    case .savePlace(let place):
      if place.isHome { for index in places.indices { places[index].isHome = false } }
      if let index = places.firstIndex(where: { $0.id == place.id }) {
        // A place that moved says nothing yet about where they are.
        if places[index].isElsewhere(than: place) { seen.removeAll { $0.id == place.id } }
        places[index] = place
      } else {
        places.append(place)
      }
    case .deletePlace(let id): places.removeAll { $0.id == id }
    default: break
    }
  }
}

extension LockCommand {
  /// Two about the same thing: only the newer one counts.
  func replaces(_ other: LockCommand) -> Bool {
    switch (self, other) {
    case (.setUsual, .setUsual), (.setRules, .setRules): true
    case (.saveDaytime, _), (.deleteDaytime, _): daytimeID != nil && daytimeID == other.daytimeID
    case (.savePlace, _), (.deletePlace, _): placeID != nil && placeID == other.placeID
    default: false
    }
  }

  var daytimeID: UUID? {
    switch self {
    case .saveDaytime(let lock): lock.id
    case .deleteDaytime(let id), .skipDaytimeToday(let id): id
    default: nil
    }
  }

  private var placeID: UUID? {
    switch self {
    case .savePlace(let place): place.id
    case .deletePlace(let id): id
    default: nil
    }
  }
}

extension SavedPlace {
  func isElsewhere(than other: SavedPlace) -> Bool {
    latitude != other.latitude || longitude != other.longitude || meters != other.meters
  }
}
