import Promises

/// What a test does to the plan's own lines. Told with `.told(question: "test", answers:)`: "on", and
/// then a line and a day each. "lastCoffee 2026-12-31" leaves the line out that day, and
/// "dimLights 2026-12-30 1320" has it at the test's own time, in minutes from midnight. They're all
/// told at once, so a day the app isn't opened is right too.
enum TestDays {
  /// Only what someone does in the day. A test never touches the lock, the unlock or an alarm.
  static let mayChange: Set<PlanLineKind> = [.lastCoffee, .dimLights]

  /// What can't be read changes nothing.
  static func hides(_ told: some Sequence<String>) -> [String: [Night]] {
    told.reduce(into: [:]) { out, one in
      guard let (kind, day, time) = read(one), time == nil else { return }
      out[kind.rawValue, default: []].append(day)
    }
  }

  static func times(_ told: some Sequence<String>) -> [String: [TestTime]] {
    told.reduce(into: [:]) { out, one in
      guard let (kind, day, time) = read(one), let time else { return }
      out[kind.rawValue, default: []].append(TestTime(night: day, at: time))
    }
  }

  private static func read(_ one: String) -> (PlanLineKind, Night, TimeOfDay?)? {
    let parts = one.split(separator: " ")
    guard (2...3).contains(parts.count), let kind = PlanLineKind(rawValue: String(parts[0])),
      mayChange.contains(kind)
    else { return nil }
    let day = parts[1].split(separator: "-").compactMap { Int($0) }
    guard day.count == 3, (1...12).contains(day[1]), (1...31).contains(day[2]) else { return nil }
    let night = Night(year: day[0], month: day[1], day: day[2])
    guard parts.count == 3 else { return (kind, night, nil) }
    guard let minutes = Int(parts[2]), (0..<1440).contains(minutes) else { return nil }
    return (kind, night, TimeOfDay(minutes: minutes))
  }

  static func hidden(on night: Night, in state: State) -> Set<PlanLineKind> {
    guard state.testRunning else { return [] }
    return mayChange.filter { state.testHides?[$0.rawValue]?.contains(night) == true }
  }

  /// The test's time for a line that day, so nobody is ever given two.
  static func time(of kind: PlanLineKind, on night: Night, in state: State) -> TimeOfDay? {
    guard state.testRunning, mayChange.contains(kind) else { return nil }
    return state.testTimes?[kind.rawValue]?.last { $0.night == night }?.at
  }
}

/// A line's time on one day of a test.
struct TestTime: Codable, Sendable, Equatable {
  var night: Night
  var at: TimeOfDay
}
