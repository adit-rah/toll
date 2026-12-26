import Foundation
import Promises
import Synchronization

/// Read part by part: one that can't be read is left out and counted, and the rest still works.
extension LockBook {
  enum CodingKeys: String, CodingKey, CaseIterable {
    case usual, rules, apps, daytime, daytimeApps, deletedApps, daytimeAppsGone, appsVoid,
      daytimeAppsVoid, places, tonight, pause, unlock
    case skippedToday, night, daytimeOn
    case later, laterApps, counted, countedByDay, ended, past, setUpAt, freeUntil, pauseEnded,
      access,
      appsReadable
    case seen, clock, zone, said, note, nights, recorded, timers, wayOuts, faults, asides, phone
  }

  /// The parts that were there and couldn't be read, when a `Lost` is given in `userInfo`.
  public final class Lost: Sendable {
    private let kept = Mutex<[String]>([])
    public init() {}
    public var parts: [String] { kept.withLock { $0 } }
    func add(_ part: String) { kept.withLock { $0.append(part) } }
  }

  public static let lost = CodingUserInfoKey(rawValue: "lost")

  public init(from decoder: Decoder) throws {
    let box = try decoder.container(keyedBy: CodingKeys.self)
    let lost = Self.lost.flatMap { decoder.userInfo[$0] as? Lost }
    func one<T: Decodable>(_ key: CodingKeys) -> T? {
      guard box.contains(key), (try? box.decodeNil(forKey: key)) != true else { return nil }
      let value = try? box.decode(T.self, forKey: key)
      if value == nil { lost?.add(key.rawValue) }
      return value
    }
    func many<T: Decodable>(_ key: CodingKeys) -> [T] {
      guard box.contains(key) else { return [] }
      guard let all = try? box.decode([Maybe<T>].self, forKey: key) else {
        lost?.add(key.rawValue)
        return []
      }
      let read = all.compactMap(\.value)
      if read.count < all.count { lost?.add(key.rawValue) }
      return read
    }
    self.init()
    usual = one(.usual)
    rules = one(.rules) ?? rules
    apps = one(.apps) ?? apps
    daytime = many(.daytime)
    daytimeApps = many(.daytimeApps)
    deletedApps = one(.deletedApps)
    daytimeAppsGone = Set(many(.daytimeAppsGone))
    appsVoid = one(.appsVoid) ?? false
    daytimeAppsVoid = Set(many(.daytimeAppsVoid))
    places = many(.places)
    tonight = one(.tonight)
    pause = one(.pause)
    unlock = one(.unlock)
    skippedToday = many(.skippedToday)
    night = one(.night)
    daytimeOn = many(.daytimeOn)
    later = many(.later)
    laterApps = many(.laterApps)
    counted = many(.counted)
    countedByDay = many(.countedByDay)
    ended = one(.ended)
    past = one(.past) ?? past
    setUpAt = one(.setUpAt)
    freeUntil = one(.freeUntil)
    pauseEnded = one(.pauseEnded)
    // An access this build can't name is not one to lock by.
    access = one(.access) ?? (box.contains(.access) ? .off : .notAsked)
    appsReadable = one(.appsReadable) ?? true
    seen = many(.seen)
    clock = one(.clock)
    zone = one(.zone)
    said = many(.said)
    note = one(.note)
    nights = many(.nights)
    recorded = one(.recorded)
    timers = one(.timers) ?? timers
    wayOuts = many(.wayOuts)
    faults = many(.faults)
    asides = one(.asides) ?? [:]
    phone = one(.phone)
  }

  private struct Maybe<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws { value = try? T(from: decoder) }
  }
}
