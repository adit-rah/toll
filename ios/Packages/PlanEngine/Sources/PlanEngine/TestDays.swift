import Promises

/// The days a test asks for something other than one of the plan's lines. Told with
/// `.told(question: "test", answers:)`: "on", and then a line and a day each, "lastCoffee 2026-12-31".
/// They're all told at once, so a day the app isn't opened is right too.
enum TestDays {
  /// Only what someone does in the day. A test never touches the lock, the unlock or an alarm.
  static let mayHide: Set<PlanLineKind> = [.lastCoffee, .dimLights]

  /// What can't be read hides nothing.
  static func read(_ told: some Sequence<String>) -> [String: [Night]] {
    var out: [String: [Night]] = [:]
    for one in told {
      let parts = one.split(separator: " ")
      guard parts.count == 2, let kind = PlanLineKind(rawValue: String(parts[0])),
        mayHide.contains(kind)
      else { continue }
      let day = parts[1].split(separator: "-").compactMap { Int($0) }
      guard day.count == 3, (1...12).contains(day[1]), (1...31).contains(day[2]) else { continue }
      out[kind.rawValue, default: []].append(Night(year: day[0], month: day[1], day: day[2]))
    }
    return out
  }

  static func hidden(on night: Night, in state: State) -> Set<PlanLineKind> {
    guard state.testRunning else { return [] }
    return mayHide.filter { state.testHides[$0.rawValue]?.contains(night) == true }
  }
}
