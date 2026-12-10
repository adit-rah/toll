import Foundation

/// The hours DeviceActivity was last asked to monitor, as clock times and the days each starts on,
/// beside the state file but readable before the first unlock after a restart (D130, D149). A wake
/// after a night's end that can't open the state still knows whether a night may be on: the
/// windows when DeviceActivity can't list its names, and the days always, since its schedules
/// repeat every day. Written by whoever registers the schedules (the app, the monitor, the block
/// screen's buttons), never by ShieldConfig. It holds no place and nothing about the person but
/// their hours.
public struct WindowsFile: Sendable {
  public let url: URL

  public init(url: URL = AppGroup.file("windows.json")) {
    self.url = url
  }

  /// Replaced whole, without data protection, so it opens before the first unlock. `windows` stays
  /// beside the days for a build from before D149, which reads it alone and holds it every day.
  public func write(_ hours: WeeklySchedule) throws {
    let rules = hours.rules.map { Contents.Rule(days: $0.days.sorted(), window: $0.window) }
    let data = try JSONEncoder().encode(Contents(windows: hours.windows, rules: rules))
    #if canImport(Darwin)
      try data.write(to: url, options: [.atomic, .noFileProtection])
    #else
      try data.write(to: url, options: .atomic)
    #endif
  }

  /// Around a change of the schedules (D149): the old hours and the new together until `register`
  /// has gone through, so a start that fails leaves every window and day that may be on, a new
  /// block's included; then the new hours alone. A write that fails leaves the file wider or gone,
  /// never short: a widening that fails removes it, since no file is unknown and unknown never
  /// lifts, where the old one could lack what's about to be on. Hours already there, as at most
  /// launches, are written neither time.
  public func change(
    to hours: WeeklySchedule, failed: (Error) -> Void = { _ in }, _ register: () throws -> Void
  ) rethrows {
    var kept = read()
    let union = WeeklySchedule.union(kept ?? WeeklySchedule(rules: []), hours)
    if union != kept {
      do {
        try write(union)
        kept = union
      } catch {
        failed(error)
        try? FileManager.default.removeItem(at: url)
        kept = nil
      }
    }
    try register()
    guard kept != hours else { return }
    do {
      try write(hours)
    } catch {
      failed(error)
    }
  }

  /// Nil when there's no file or it can't be read in full: a list missing a window could lift a
  /// night that's on, so it's all or nothing. A file from before D149 has no days: every window
  /// holds every day.
  public func read() -> WeeklySchedule? {
    guard let data = try? Data(contentsOf: url),
      let contents = try? JSONDecoder().decode(Contents.self, from: data)
    else { return nil }
    guard let rules = contents.rules else {
      return .merged(contents.windows.map { .init(days: Weekday.all, window: $0) })
    }
    // Written together: a rule without a day, or a list that doesn't cover every window, isn't
    // this file's.
    guard rules.allSatisfy({ !$0.days.isEmpty }),
      Set(rules.map(\.window)) == Set(contents.windows)
    else { return nil }
    return .merged(rules.map { .init(days: Set($0.days), window: $0.window) })
  }

  struct Contents: Codable {
    /// Strict, unlike the state's lossy rule: a day dropped here would lift a block that's on.
    struct Rule: Codable {
      var days: [Weekday]
      var window: TimeWindow
    }

    var windows: [TimeWindow]
    var rules: [Rule]?

    enum CodingKeys: String, CodingKey { case windows, rules }

    init(windows: [TimeWindow], rules: [Rule]?) {
      self.windows = windows
      self.rules = rules
    }

    init(from decoder: Decoder) throws {
      let c = try decoder.container(keyedBy: CodingKeys.self)
      windows = try c.decode([TimeWindow].self, forKey: .windows)
      rules = try c.decodeIfPresent([Rule].self, forKey: .rules)
    }
  }
}
