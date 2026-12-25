/// Whether Phone, FaceTime and Messages can be shut, and whether help can still be reached then.
public enum Reach {
  public static let apps = ["Phone", "FaceTime", "Messages"]

  /// The ways of picking that are tried, each asked about all three apps.
  public static let ways: [(key: String, title: String)] = [
    ("picked", "In the app list, can each be picked on its own?"),
    ("shut", "Picked one by one, lock on: is it shut?"),
    (
      "allowed",
      "Pick “All Apps & Categories”, with all three on the list in Settings → Screen Time → "
        + "Always Allowed. Lock on: is it shut?"
    ),
    (
      "removed",
      "“All Apps & Categories” again, with all three taken off Always Allowed (say No to any "
        + "iPhone won't let you take off). Lock on: is it shut?"
    ),
  ]

  public static func key(_ way: String, _ app: String) -> String { "\(way)-\(app)" }

  /// A number safe to try: one with at least 7 digits, so never a short emergency or crisis number.
  public static func ownNumber(_ typed: String) -> String? {
    let kept = typed.filter { "+0123456789".contains($0) }
    return kept.filter { $0 != "+" }.count >= 7 ? kept : nil
  }
}

extension Judge {
  static func reach(_ entries: [Entry]) -> Verdict {
    func answer(_ asked: String) -> Bool? {
      kind(entries, "reach.answer").last { $0.fields["asked"] == asked }?.flag("yes")
    }
    guard !kind(entries, "reach.answer").isEmpty else {
      return Verdict(.reach, .cantTell, "not tried yet")
    }
    func yes(_ way: String) -> String {
      let named = Reach.apps.filter { answer(Reach.key(way, $0)) == true }
      return named.isEmpty ? "none" : named.joined(separator: " and ")
    }
    var seen = [
      "can be picked: \(yes("picked"))", "shut one by one: \(yes("shut"))",
      "shut by all apps: \(yes("allowed"))", "with Always Allowed emptied: \(yes("removed"))",
    ]
    func everShut(_ app: String) -> Bool {
      ["shut", "allowed", "removed"].contains { answer(Reach.key($0, app)) == true }
    }
    let links = [("call", "Phone"), ("text", "Messages")]
    for (link, app) in links {
      if let went = answer(link) {
        seen.append("\(link) link \(went ? "went through" : "didn't go through") with \(app) shut")
      }
    }
    let words = seen.joined(separator: "; ")
    if links.contains(where: { answer($0.0) == false }) { return Verdict(.reach, .fail, words) }
    let asked = Reach.ways.flatMap { way in Reach.apps.map { Reach.key(way.key, $0) } }
    let done =
      asked.allSatisfy { answer($0) != nil }
      && links.allSatisfy { answer($0.0) == true || !everShut($0.1) }
    return Verdict(.reach, done ? .pass : .cantTell, words)
  }
}
