import Foundation

/// The earlier app's one file, from any version of it to its last shape. A step works on the file as
/// it was written, so nothing that changes later can break reading an old one. A version that only
/// added something needs no step: what's missing reads as not chosen.
enum EarlierSteps {
  /// The last version there was.
  static let last = 15

  struct Found {
    var object: [String: Any]
    var schema: Int
    /// A version this has never seen wrote it. It's still read, as far as it can be.
    var isNewer: Bool
  }

  static func read(_ data: Data) -> Found? {
    guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
      return nil
    }
    let schema = schema(of: object)
    guard schema > 1 || object["settings"] is [String: Any] else { return nil }
    var new = object
    for step in steps where step.from >= schema { new = step.run(new) }
    return Found(
      object: new, schema: schema, isNewer: (object["minReader"] as? Int ?? schema) > last)
  }

  /// A file without `minReader` came from a version that kept whatever number it found, so a higher
  /// one says nothing about its shape.
  private static func schema(of object: [String: Any]) -> Int {
    if object["schema"] == nil, object["settings"] != nil { return 1 }
    let written = object["schema"] as? Int ?? 2
    return object["minReader"] == nil ? min(written, 2) : written
  }

  private struct Step: Sendable {
    let from: Int
    let run: @Sendable ([String: Any]) -> [String: Any]
  }

  private static let steps = [
    Step(from: 1, run: oneToTwo), Step(from: 8, run: eightToNine),
    Step(from: 12, run: twelveToThirteen),
  ]

  /// One lock at one home becomes a list of locks and places.
  @Sendable private static func oneToTwo(_ old: [String: Any]) -> [String: Any] {
    var new = old
    let settings = Raw(old["settings"])
    let home = settings["home"]
    func lock(_ from: Raw) -> [String: Any]? {
      guard let window = from["window"].value else { return nil }
      var lock: [String: Any] = [
        "id": "sleep", "kind": "sleep",
        "schedule": ["rules": [["days": Array(1...7), "window": window]]],
      ]
      lock["apps"] = from["blocked"].value
      if home.value != nil { lock["place"] = "home" }
      return lock
    }
    new["blocks"] = [lock(settings)].compactMap(\.self)
    if let held = lock(Raw(old["pending"])) {
      new["pending"] = ["sleep": ["save": ["_0": held]]]
    } else {
      new["pending"] = nil
    }
    if var place = home.value as? [String: Any] {
      place["id"] = "home"
      place["name"] = ""
      new["places"] = [place]
      let seen = Raw(old["presence"])
      if let inside = seen["isHome"].bool, let at = seen["at"].value {
        new["presence"] = ["home": ["isInside": inside, "at": at]]
      }
    }
    new["location"] = old["homeCheck"] as? String == "windowOnly" ? "scheduleOnly" : "places"
    if old["blockOn"] as? Bool == true, let end = old["blockEndsAt"] {
      new["runtime"] = ["active": ["sleep": end]]
    }
    new["trial"] = ["entitled": old["entitled"] ?? true]
    return new
  }

  /// One number of unlocks for every lock becomes the night's own.
  @Sendable private static func eightToNine(_ old: [String: Any]) -> [String: Any] {
    var new = old
    let night = (old["blocks"] as? [[String: Any]])?.first { $0["kind"] as? String == "sleep" }
    if let pool = old["unlocks"], let id = night?["id"] as? String { new["supplies"] = [id: pool] }
    return new
  }

  /// A night with a bedtime after midnight was filed under the evening. From here on it's filed under
  /// the day the bedtime is on.
  @Sendable private static func twelveToThirteen(_ old: [String: Any]) -> [String: Any] {
    var new = old
    if let locks = old["blocks"] as? [Any] { new["blocks"] = locks.map(refiled) }
    if let pending = old["pending"] as? [String: Any] {
      new["pending"] = pending.mapValues { edit -> Any in
        guard var edit = edit as? [String: Any], var save = edit["save"] as? [String: Any],
          let lock = save["_0"]
        else { return edit }
        save["_0"] = refiled(lock)
        edit["save"] = save
        return edit
      }
    }
    return new
  }

  private static func refiled(_ lock: Any) -> Any {
    guard var lock = lock as? [String: Any], lock["kind"] as? String == "sleep",
      var schedule = lock["schedule"] as? [String: Any], let rules = schedule["rules"] as? [Any]
    else { return lock }
    schedule["rules"] = rules.map { rule -> Any in
      guard var moved = rule as? [String: Any], let days = moved["days"] as? [Int],
        Set(days.filter((1...7).contains)).count < 7,
        let start = Raw(rule)["window"]["start"].time, start.minutes < 720
      else { return rule }
      moved["days"] = days.map { (1...7).contains($0) ? $0 % 7 + 1 : $0 }
      return moved
    }
    lock["schedule"] = schedule
    return lock
  }
}
