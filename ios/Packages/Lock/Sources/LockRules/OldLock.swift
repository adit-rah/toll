import Foundation
import Promises

/// What the lock before this one left on a phone: `state.json`, as far as it's about the lock. Only
/// ever read. One bad part is left out, and the rest still comes across.
public struct OldLock: Equatable, Sendable {
  struct Block: Equatable, Sendable {
    var id = ""
    var name = ""
    var isNight = false
    var isOn = true
    var place: String?
    var hours: [Hours] = []
    var apps = AppChoice()
    var unlocksAWeek = 3
  }
  struct Hours: Equatable, Sendable {
    /// 1 is Sunday: the days it starts on, or for the night the evenings it belongs to.
    var weekdays: Set<Int>
    var from: TimeOfDay
    var to: TimeOfDay
  }
  struct Unlock: Equatable, Sendable {
    var opens: Date
    var opened: Date?
    var ends: Date?
    var block: String?
  }
  struct Off: Equatable, Sendable {
    var since: Date
    var until: Date?
  }

  var blocks: [Block] = []
  /// Changes made while a block was on, and nil for one that was deleted.
  var later: [String: Block?] = [:]
  var places: [SavedPlace] = []
  var seen: [PlaceSeen] = []
  /// Minutes the night locks before its hours and unlocks after them.
  var before = 0
  var after = 0
  /// The blocks that are on, and when each ends.
  var on: [String: Date] = [:]
  var ended: [String: Date] = [:]
  var unlock: Unlock?
  var off: Off?
  /// The night's unlocks this week, and the day that week began.
  var used = 0
  var week: Date?
  var setUpAt: Date?
  var isAllowed: Bool?
  var clock: ClockAnchor?
  /// Someone ended the old lock by hand.
  public var wasEnded = false

  var night: Block? { blocks.first(where: \.isNight) }

  /// Nil when nobody ever set it up, or nothing in it can be read.
  public init?(_ data: Data) {
    guard let found = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
      return nil
    }
    let all = found["schema"] == nil && found["settings"] != nil ? Self.secondShape(found) : found
    // Every version that wrote its oldest reader wrote its own number right.
    let version = all["minReader"] == nil ? min(all.int("schema") ?? 2, 2) : all.int("schema") ?? 2
    let after = all.object("after")
    let gap = all.object("gap")
    let runtime = all.object("runtime")
    self.before = max(0, gap.int("minutes") ?? 0)
    self.after = max(0, after.int("minutes") ?? 0)
    blocks = all.objects("blocks").compactMap { Self.block($0, version) }
    for (id, edit) in all.object("pending") {
      guard let edit = edit as? [String: Any] else { continue }
      if edit["delete"] != nil { later[id] = .some(nil) }
      if let block = Self.block(edit.object("save").object("_0"), version) { later[id] = block }
    }
    let home = blocks.first(where: \.isNight)?.place ?? "home"
    let moved = all.object("pendingPlaces")
    places = all.objects("places").compactMap { place in
      Self.place(place["id"].flatMap { moved["\($0)"] as? [String: Any] } ?? place, home: home)
    }
    seen = all.object("presence").compactMap { id, seen in
      guard let seen = seen as? [String: Any], let at = seen.date("at"),
        let isInside = seen["isInside"] as? Bool
      else { return nil }
      return PlaceSeen(id: UUID(old: id), isInside: isInside, at: at)
    }
    if all.string("location") == "scheduleOnly" { seen = [] }
    on = runtime.object("active").compactMapValues { Date(old: $0) }
    ended = runtime.object("lastEnd").compactMapValues { Date(old: $0) }
    let door = all.object("door")
    unlock = door.date("waitEndsAt").map {
      Unlock(
        opens: $0, opened: door.date("openedAt"), ends: door.date("expiresAt"),
        block: door.string("block"))
    }
    off = all.objects("offs").last { $0["ended"] == nil }.flatMap { off in
      off.date("since").map { Off(since: $0, until: off.date("until")) }
    }
    let supply =
      version < 9
      ? all.object("unlocks") : all.object("supplies").object(night?.id ?? "")
    used = supply.int("spent") ?? 0
    week = supply.date("week")
    setUpAt = all.date("setupFinishedAt")
    isAllowed = all["screenTimeAllowed"] as? Bool
    let anchor = runtime.object("clockAnchor")
    if let boot = anchor.string("bootID"), let offset = anchor["offset"] as? Double {
      clock = ClockAnchor(
        at: Date(timeIntervalSinceReferenceDate: offset), ticks: Ticks(boot: boot, seconds: 0))
    }
    guard setUpAt != nil, night?.hours.isEmpty == false else { return nil }
  }

  private static func block(_ block: [String: Any], _ version: Int) -> Block? {
    guard let id = block.string("id") else { return nil }
    let isNight = block.string("kind") == "sleep"
    let hours = block.object("schedule").objects("rules").compactMap { rule -> Hours? in
      let window = rule.object("window")
      guard let from = window.time("start"), let to = window.time("end"),
        var days = rule["days"] as? [Int], from != to
      else { return nil }
      days = days.filter { (1...7).contains($0) }
      // A night that starts after midnight belongs to the evening before. Early versions already
      // saved the evening.
      if isNight, from.minutes < 720, version >= 13 { days = days.map { $0 == 1 ? 7 : $0 - 1 } }
      // Theirs: Monday is 1 and Sunday 7.
      return Hours(weekdays: Set(days.map { $0 % 7 + 1 }), from: from, to: to)
    }
    let kept = (block.int("keptOpenCount") ?? 0) > 0 ? block.data("keptOpen") : nil
    return Block(
      id: id, name: block.string("name") ?? "", isNight: isNight,
      isOn: block["isOn"] as? Bool ?? true, place: block.string("place"), hours: hours,
      apps: AppChoice(
        data: block.data("apps"),
        count: (block.int("appCount") ?? 0) + (block.int("categoryCount") ?? 0), keptOpen: kept),
      unlocksAWeek: block.object("pauses").int("weekly") ?? 3)
  }

  private static func place(_ place: [String: Any], home: String) -> SavedPlace? {
    guard let id = place.string("id"), let latitude = place["latitude"] as? Double,
      let longitude = place["longitude"] as? Double
    else { return nil }
    return SavedPlace(
      id: UUID(old: id), name: place.string("name") ?? "", latitude: latitude,
      longitude: longitude, meters: place["radiusMeters"] as? Double ?? 150, isHome: id == home)
  }
}

extension [String: Any] {
  fileprivate func object(_ key: String) -> [String: Any] { self[key] as? [String: Any] ?? [:] }
  fileprivate func objects(_ key: String) -> [[String: Any]] {
    (self[key] as? [Any] ?? []).compactMap { $0 as? [String: Any] }
  }
  fileprivate func string(_ key: String) -> String? { self[key] as? String }
  fileprivate func int(_ key: String) -> Int? { self[key] as? Int }
  fileprivate func date(_ key: String) -> Date? { self[key].flatMap { Date(old: $0) } }
  fileprivate func data(_ key: String) -> Data? { string(key).flatMap { Data(base64Encoded: $0) } }
  fileprivate func time(_ key: String) -> TimeOfDay? {
    string(key).flatMap { TimeOfDay(clock: $0) }
  }
}

extension Date {
  fileprivate init?(old value: Any) {
    guard let text = value as? String,
      let date = try? Date(text, strategy: .iso8601)
    else { return nil }
    self = date
  }
}

extension UUID {
  /// The same id every time for the same old name: "home" and "study" weren't ids.
  init(old name: String) {
    if let id = UUID(uuidString: name) {
      self = id
      return
    }
    var bytes: [UInt8] = []
    for seed: UInt64 in [0xcbf2_9ce4_8422_2325, 0x9e37_79b9_7f4a_7c15] {
      let hash = name.utf8.reduce(seed) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 }
      bytes += (0..<8).map { UInt8(truncatingIfNeeded: hash >> (8 * $0)) }
    }
    self = bytes.withUnsafeBytes { UUID(uuid: $0.loadUnaligned(as: uuid_t.self)) }
  }
}
