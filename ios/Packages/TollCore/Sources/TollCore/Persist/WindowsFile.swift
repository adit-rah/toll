import Foundation

/// The hours the state schedules, as clock times and the days each starts on, beside the state
/// file but readable before the first unlock after a restart (D130, D149). A wake after a night's
/// end that can't open the state still knows whether a night may be on: the windows beside
/// DeviceActivity's names, and the days, since its schedules repeat every day. Written by whoever
/// saves the state (the app, the monitor, the block screen's buttons), never by ShieldConfig. It
/// holds no place and nothing about the person but their hours.
public struct WindowsFile: Sendable {
  public let url: URL

  public init(url: URL = AppGroup.file("windows.json")) {
    self.url = url
  }

  /// Replaced whole, without data protection, so it opens before the first unlock. `windows` stays
  /// beside the days for a build from before D149, which reads it alone and holds it every day.
  /// `hold` is the instant of the wake at the end of a lock from another time zone (D148): an
  /// absolute time, so a later change of zone doesn't move it; a build before it ignores it.
  public func write(_ hours: WeeklySchedule, hold: Date? = nil) throws {
    let rules = hours.rules.map { Contents.Rule(days: $0.days.sorted(), window: $0.window) }
    let data = try JSONEncoder().encode(
      Contents(windows: hours.windows, rules: rules, hold: hold))
    #if canImport(Darwin)
      try data.write(to: url, options: [.atomic, .noFileProtection])
    #else
      try data.write(to: url, options: .atomic)
    #endif
  }

  /// The hours the state just saved schedules, kept inside the state's lock after every saved
  /// write (D149). So the file follows the latest state whatever DeviceActivity did with them: a
  /// start that fails can't leave it short, and no process writes older hours after newer ones.
  /// Unchanged hours, the usual case, aren't written. Hours that can't be written remove the file,
  /// since no file is unknown and unknown never lifts, where the old one could lack a block that's
  /// on.
  public func keep(_ hours: WeeklySchedule, hold: Date?, failed: (String) -> Void = { _ in }) {
    guard read() != hours || readHold() != hold else { return }
    do {
      try write(hours, hold: hold)
    } catch {
      failed("not written: \(error.localizedDescription)")
      guard FileManager.default.fileExists(atPath: url.path) else { return }
      do {
        try FileManager.default.removeItem(at: url)
      } catch {
        failed("not removed either, so it may be out of date: \(error.localizedDescription)")
      }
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

  /// The wake at a lock's end, kept with the hours (D148); nil with none or no file.
  public func readHold() -> Date? {
    guard let data = try? Data(contentsOf: url) else { return nil }
    return (try? JSONDecoder().decode(Contents.self, from: data))?.hold
  }

  struct Contents: Codable {
    /// Strict, unlike the state's lossy rule: a day dropped here would lift a block that's on.
    struct Rule: Codable {
      var days: [Weekday]
      var window: TimeWindow
    }

    var windows: [TimeWindow]
    var rules: [Rule]?
    var hold: Date?

    enum CodingKeys: String, CodingKey { case windows, rules, hold }

    init(windows: [TimeWindow], rules: [Rule]?, hold: Date? = nil) {
      self.windows = windows
      self.rules = rules
      self.hold = hold
    }

    init(from decoder: Decoder) throws {
      let c = try decoder.container(keyedBy: CodingKeys.self)
      windows = try c.decode([TimeWindow].self, forKey: .windows)
      rules = try c.decodeIfPresent([Rule].self, forKey: .rules)
      hold = try? c.decodeIfPresent(Date.self, forKey: .hold)
    }
  }
}
