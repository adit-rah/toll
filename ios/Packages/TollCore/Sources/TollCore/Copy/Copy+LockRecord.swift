extension Copy {
  /// How many of the nights apps were due to lock did, on time (#313, D171). Facts about Dusk,
  /// never about the person.
  public enum LockRecord {
    public static let title = "Locked on time"

    static func value(_ n: Int, of due: Int) -> String { "\(n) of \(due)" }

    static func detail(nights n: Int) -> String {
      n == 1
        ? "Nights apps were due to lock, last night"
        : "Nights apps were due to lock, last \(n) nights"
    }

    static func missed(_ n: Int) -> String { "\(nights(n)) didn't lock" }
    static func late(_ n: Int) -> String { "\(nights(n)) locked late" }
    static func unknown(_ n: Int) -> String { "\(Copy.name) can't tell for \(nights(n))" }

    private static func nights(_ n: Int) -> String { n == 1 ? "1 night" : "\(n) nights" }

    static func spoken(value: String, detail: String, lines: [String]) -> String {
      (["\(title): \(value)", detail] + lines).map { "\($0)." }.joined(separator: " ")
    }
  }
}
