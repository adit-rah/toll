import Foundation

/// Setup's saved progress (D133): one small JSON file in the app's own Application Support, never
/// the App Group. Written whole on each step, removed at Ready's Done. A file that can't be read
/// is removed and setup starts at Welcome.
public struct SetupDraftFile: Sendable {
  public let url: URL

  public init(url: URL) {
    self.url = url
  }

  /// The app's own copy; nil if iOS gives no Application Support folder.
  public static var app: SetupDraftFile? {
    FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first.map {
      SetupDraftFile(url: $0.appending(path: "setup-draft.json"))
    }
  }

  public func load() -> SetupDraft? {
    guard let data = try? Data(contentsOf: url) else { return nil }
    guard let draft = try? JSONDecoder().decode(SetupDraft.self, from: data) else {
      clear()
      return nil
    }
    return draft
  }

  /// The draft can hold what Health said about the person's sleep (`estimate`), so it stays out of
  /// backups like the night log (D131); the atomic write replaces the file and its mark, hence
  /// every time.
  public func save(_ draft: SetupDraft) {
    guard let data = try? JSONEncoder().encode(draft) else { return }
    try? FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? data.write(to: url, options: .atomic)
    AppGroup.keepOutOfBackup(url)
  }

  public func clear() {
    try? FileManager.default.removeItem(at: url)
  }
}

/// Every key is required but the estimate and the apps: a draft missing one came from no build
/// that wrote it, and starting at Welcome loses only a few taps.
extension SetupDraft: Codable {
  enum CodingKeys: String, CodingKey {
    case step, asleep, wake, weekendsDiffer, weekendAsleep, weekendWake, before, after, health
    case estimate, apps
  }

  private enum BufferKeys: String, CodingKey { case start, target }
  private enum EstimateKeys: String, CodingKey {
    case nights, asleep, wake, weekendAsleep, weekendWake
  }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    guard let step = Step(rawValue: try c.decode(String.self, forKey: .step)) else {
      throw DecodingError.dataCorruptedError(
        forKey: .step, in: c, debugDescription: "a step this build doesn't have")
    }
    self.step = step
    asleep = try c.decode(ClockTime.self, forKey: .asleep)
    wake = try c.decode(ClockTime.self, forKey: .wake)
    weekendsDiffer = try c.decode(Bool.self, forKey: .weekendsDiffer)
    weekendAsleep = try c.decode(ClockTime.self, forKey: .weekendAsleep)
    weekendWake = try c.decode(ClockTime.self, forKey: .weekendWake)
    before = try Self.buffer(c, .before)
    after = try Self.buffer(c, .after)
    health = try c.decode(Bool.self, forKey: .health)
    apps = try c.decodeIfPresent(Data.self, forKey: .apps)
    if c.contains(.estimate), try !c.decodeNil(forKey: .estimate) {
      let e = try c.nestedContainer(keyedBy: EstimateKeys.self, forKey: .estimate)
      let weekendAsleep = try e.decodeIfPresent(ClockTime.self, forKey: .weekendAsleep)
      let weekendWake = try e.decodeIfPresent(ClockTime.self, forKey: .weekendWake)
      estimate = SleepEstimate(
        nights: try e.decode(Int.self, forKey: .nights),
        usual: .init(
          asleep: try e.decode(ClockTime.self, forKey: .asleep),
          wake: try e.decode(ClockTime.self, forKey: .wake)),
        weekends: weekendAsleep.flatMap { a in weekendWake.map { .init(asleep: a, wake: $0) } })
    }
  }

  public func encode(to encoder: Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(step.rawValue, forKey: .step)
    try c.encode(asleep, forKey: .asleep)
    try c.encode(wake, forKey: .wake)
    try c.encode(weekendsDiffer, forKey: .weekendsDiffer)
    try c.encode(weekendAsleep, forKey: .weekendAsleep)
    try c.encode(weekendWake, forKey: .weekendWake)
    for (key, buffer) in [(CodingKeys.before, before), (.after, after)] {
      var b = c.nestedContainer(keyedBy: BufferKeys.self, forKey: key)
      try b.encode(buffer.start, forKey: .start)
      try b.encode(buffer.target, forKey: .target)
    }
    try c.encode(health, forKey: .health)
    try c.encodeIfPresent(apps, forKey: .apps)
    if let estimate {
      var e = c.nestedContainer(keyedBy: EstimateKeys.self, forKey: .estimate)
      try e.encode(estimate.nights, forKey: .nights)
      try e.encode(estimate.usual.asleep, forKey: .asleep)
      try e.encode(estimate.usual.wake, forKey: .wake)
      try e.encodeIfPresent(estimate.weekends?.asleep, forKey: .weekendAsleep)
      try e.encodeIfPresent(estimate.weekends?.wake, forKey: .weekendWake)
    }
  }

  private static func buffer(_ c: KeyedDecodingContainer<CodingKeys>, _ key: CodingKeys) throws
    -> Fit.Buffer
  {
    let b = try c.nestedContainer(keyedBy: BufferKeys.self, forKey: key)
    return Fit.Buffer(
      start: try b.decode(Int.self, forKey: .start), target: try b.decode(Int.self, forKey: .target)
    )
  }
}
