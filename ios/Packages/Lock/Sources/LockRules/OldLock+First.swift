import Foundation

extension OldLock {
  /// The very first file had one window, one home and one list of apps. The same in the shape every
  /// later one has.
  static func secondShape(_ first: [String: Any]) -> [String: Any] {
    func block(_ settings: Any?) -> [String: Any]? {
      guard let settings = settings as? [String: Any], let window = settings["window"] else {
        return nil
      }
      var block: [String: Any] = [
        "id": "sleep", "kind": "sleep", "appCount": 1,
        "schedule": ["rules": [["days": Array(1...7), "window": window]]],
      ]
      block["apps"] = settings["blocked"]
      if settings["home"] is [String: Any] { block["place"] = "home" }
      return block
    }
    var all = first
    all["schema"] = 2
    all["blocks"] = [block(first["settings"])].compactMap { $0 }
    if let later = block(first["pending"]) {
      all["pending"] = ["sleep": ["save": ["_0": later]]]
    } else {
      all["pending"] = nil
    }
    if var home = (first["settings"] as? [String: Any])?["home"] as? [String: Any] {
      home["id"] = "home"
      all["places"] = [home]
    }
    if let seen = first["presence"] as? [String: Any] {
      all["presence"] = [
        "home": ["isInside": seen["isHome"] ?? false, "at": seen["at"] ?? ""]
      ]
    }
    var runtime: [String: Any] = [:]
    if first["blockOn"] as? Bool == true, let end = first["blockEndsAt"] {
      runtime["active"] = ["sleep": end]
    }
    if let end = first["lastNightEnd"] { runtime["lastEnd"] = ["sleep": end] }
    runtime["clockAnchor"] = first["clockAnchor"]
    all["runtime"] = runtime
    return all
  }
}
