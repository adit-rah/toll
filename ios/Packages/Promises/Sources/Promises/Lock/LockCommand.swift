import Foundation

/// Everything that can change the lock. A button, a widget, Siri, a friend's note and the plan all send
/// these, and nothing else can move a lock.
public enum LockCommand: Codable, Sendable, Equatable {
  case lockNow(from: Doorway)
  /// Takes back a lock made by hand. A widget is redrawn late, so from one it works for 5 minutes.
  case undo(from: Doorway)
  /// After "Undo" is gone and before the usual lock time: apps unlock after the 1-minute wait, and
  /// nothing is counted. `keepLocked` calls it off.
  case endEarlyLock
  /// The apps to lock, from iPhone's own picker. `for` is a daytime lock; nil is the night. While
  /// apps are locked it's kept, and starts tomorrow.
  case choose(AppChoice, for: UUID? = nil)
  /// The same apps, as iPhone now names them. It applies at once.
  case refresh(AppChoice, for: UUID? = nil)
  /// Tonight only: lock at this moment, at most `latest` after the usual time.
  case lockLater(Date)
  /// Tonight only, agreed with a friend. Never later than the person's own lock,
  /// and never more than 6 hours before it.
  case turnIn(Date, with: UUID)
  /// Tonight only: an early start, a late event, or a step before the clocks change.
  case tonight(Span)
  case skipTonight
  /// Drops whatever tonight changed.
  case useUsualTonight
  case unlock(UnlockKind)
  /// Someone reaches for help from another person: apps are open for an hour. Never refused. Only its
  /// end is known while it lasts, and nothing is written down about it.
  case unlockForHelp
  case keepLocked
  case lockAgain
  case imUp
  case pause(PauseReason, until: Date?)
  case resume
  /// From now on. While apps are locked it's kept, and starts tomorrow.
  case setUsual(UsualHours)
  case setRules(NightRules)
  case saveDaytime(DaytimeLock)
  case skipDaytimeToday(UUID)
  /// Takes that back. During its hours it locks at once.
  case unskipDaytime(UUID)
  /// Its own apps are kept until the next noon or the next one deleted, whichever comes first:
  /// `saveDaytime` with the same id brings them back.
  case deleteDaytime(UUID)
  case savePlace(SavedPlace)
  case deletePlace(UUID)
  /// Lifts every lock first, then forgets everything.
  case deleteEverything

  /// How long after the usual lock time someone can move tonight's, in all.
  public static let latest: TimeInterval = 120 * 60
}

/// Where a command came from. The lock treats them all alike; the night's record keeps it.
public enum Doorway: String, Codable, Sendable, CaseIterable {
  case app, widget, siri, controlCenter, actionButton, focus, charging, friend, watch
}

/// The chosen apps, as iPhone gave them. Only the code that talks to iPhone can open the data.
public struct AppChoice: Codable, Sendable, Equatable, Hashable {
  public var data: Data?
  public var count: Int
  /// Apps that stay open inside a chosen category.
  public var keptOpen: Data?

  public init(data: Data? = nil, count: Int = 0, keptOpen: Data? = nil) {
    self.data = data
    self.count = count
    self.keptOpen = keptOpen
  }
}

/// Lock and unlock times, as many as 3 different patterns.
public struct UsualHours: Codable, Sendable, Equatable {
  /// By the evening's weekday, 1 is Sunday. A missing one has no lock.
  public var byWeekday: [Int: Hours]

  public init(byWeekday: [Int: Hours]) { self.byWeekday = byWeekday }

  public init(every hours: Hours) {
    byWeekday = Dictionary(uniqueKeysWithValues: (1...7).map { ($0, hours) })
  }

  /// Friday and Saturday nights have their own.
  public init(weeknights: Hours, weekend: Hours) {
    self.init(every: weeknights)
    byWeekday[6] = weekend
    byWeekday[7] = weekend
  }

  /// One weekday's, or with no lock that night those of the last night before it that has one: someone
  /// keeps the same hours whether apps lock or not.
  public func nearest(to weekday: Int) -> Hours? {
    (0..<7).lazy.compactMap { byWeekday[(weekday - 1 - $0 + 7) % 7 + 1] }.first
  }

  public struct Hours: Codable, Sendable, Hashable {
    public var lock: TimeOfDay
    public var unlock: TimeOfDay
    /// Chosen by hand. The plan suggests nothing about it for 4 weeks.
    public var byHand: Bool

    public init(lock: TimeOfDay, unlock: TimeOfDay, byHand: Bool = false) {
      self.lock = lock
      self.unlock = unlock
      self.byHand = byHand
    }
  }
}

public struct NightRules: Codable, Sendable, Equatable {
  /// 1, 3 or 5 a week. Nil is no limit. "It's urgent" is never counted.
  public var unlocksAWeek: Int?
  public var onlyAtHome: Bool

  public init(unlocksAWeek: Int? = 3, onlyAtHome: Bool = false) {
    self.unlocksAWeek = unlocksAWeek
    self.onlyAtHome = onlyAtHome
  }
}

/// Where a lock works. Home is one of these. It never leaves the phone.
public struct SavedPlace: Codable, Sendable, Equatable, Identifiable {
  public let id: UUID
  public var name: String
  public var latitude: Double
  public var longitude: Double
  public var meters: Double
  public var isHome: Bool

  public init(
    id: UUID, name: String, latitude: Double, longitude: Double, meters: Double,
    isHome: Bool = false
  ) {
    self.id = id
    self.name = name
    self.latitude = latitude
    self.longitude = longitude
    self.meters = meters
    self.isHome = isHome
  }
}

public struct DaytimeLock: Codable, Sendable, Equatable, Identifiable {
  public let id: UUID
  public var name: String
  public var weekdays: Set<Int>
  public var from: TimeOfDay
  public var to: TimeOfDay
  /// A place someone set, by its id. Nil is anywhere.
  public var place: UUID?
  public var on: Bool

  public init(
    id: UUID, name: String, weekdays: Set<Int>, from: TimeOfDay, to: TimeOfDay, place: UUID? = nil,
    on: Bool = true
  ) {
    self.id = id
    self.name = name
    self.weekdays = weekdays
    self.from = from
    self.to = to
    self.place = place
    self.on = on
  }
}

extension DaytimeLock {
  /// The days are written in order, so that the same locks are the same bytes in a file or a backup.
  public func encode(to encoder: any Encoder) throws {
    var values = encoder.container(keyedBy: CodingKeys.self)
    try values.encode(id, forKey: .id)
    try values.encode(name, forKey: .name)
    try values.encode(weekdays.sorted(), forKey: .weekdays)
    try values.encode(from, forKey: .from)
    try values.encode(to, forKey: .to)
    try values.encodeIfPresent(place, forKey: .place)
    try values.encode(on, forKey: .on)
  }
}
