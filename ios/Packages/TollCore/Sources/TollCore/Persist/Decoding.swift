import Foundation

// Every stored type decodes lossily (`Lossy.swift`): a missing key takes its default, so adding a
// field never makes an existing file unreadable, and a value that can't be read falls back or is
// dropped on its own. Only what identifies a thing (an id, a place's centre, a window's times) is
// required; without it the element is dropped, never the file.

extension DuskState {
  /// The lock's keys are its own (`SavedLock`), beside these in the same object.
  enum CodingKeys: String, CodingKey {
    case schema, minReader, writtenBy, trial, runtime
    case dismissedCards, lastNightSeen, headsUp, gap, after, health, helpers, flows, recoveredAt
    case timing, dawn
  }

  /// The heads-up's two values sit among the lock's in `runtime`, where they have always been.
  enum RuntimeKeys: String, CodingKey { case nextHeadsUp, headsUpNight }

  private struct Runtime: Encodable {
    var lock: RuntimeState
    var nextHeadsUp: HeadsUpMark?
    var headsUpNight: Date?

    func encode(to encoder: Encoder) throws {
      try lock.encode(to: encoder)
      var c = encoder.container(keyedBy: RuntimeKeys.self)
      try c.encodeIfPresent(nextHeadsUp, forKey: .nextHeadsUp)
      try c.encodeIfPresent(headsUpNight, forKey: .headsUpNight)
    }
  }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.init()
    lock = try SavedLock(from: decoder)
    schema = c.lossy(.schema, or: DuskState.schema)
    minReader = c.lossy(.minReader, or: schema)
    writtenBy = c.lossy(.writtenBy)
    trial = c.lossy(.trial, or: TrialState())
    dismissedCards = c.lossySet(.dismissedCards)
    lastNightSeen = c.lossy(.lastNightSeen)
    // Missing only where a build that had it on by default left it unsettled (`Migration.v6to7`).
    headsUp = c.lossy(.headsUp)
    gap = c.lossy(.gap, or: Gap())
    after = c.lossy(.after, or: Gap.none(target: TollConfig.defaults.after.target))
    health = c.lossy(.health, or: false)
    helpers = c.lossy(.helpers, or: Helpers())
    flows = c.lossyMap(.flows)
    recoveredAt = c.lossy(.recoveredAt)
    timing = c.lossy(.timing, or: Timing())
    dawn = c.lossy(.dawn, or: Dawn())
    // A `runtime` that can't be read is counted once, by the lock.
    if let runtime = try? c.nestedContainer(keyedBy: RuntimeKeys.self, forKey: .runtime) {
      nextHeadsUp = runtime.lossy(.nextHeadsUp)
      headsUpNight = runtime.lossy(.headsUpNight)
    }
  }

  public func encode(to encoder: Encoder) throws {
    try lock.encode(
      to: encoder,
      runtime: Runtime(lock: runtime, nextHeadsUp: nextHeadsUp, headsUpNight: headsUpNight))
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(schema, forKey: .schema)
    try c.encode(minReader, forKey: .minReader)
    try c.encodeIfPresent(writtenBy, forKey: .writtenBy)
    try c.encode(trial, forKey: .trial)
    try c.encode(dismissedCards, forKey: .dismissedCards)
    try c.encodeIfPresent(lastNightSeen, forKey: .lastNightSeen)
    try c.encodeIfPresent(headsUp, forKey: .headsUp)
    try c.encode(gap, forKey: .gap)
    try c.encode(after, forKey: .after)
    try c.encode(health, forKey: .health)
    try c.encode(helpers, forKey: .helpers)
    try c.encode(flows, forKey: .flows)
    try c.encodeIfPresent(recoveredAt, forKey: .recoveredAt)
    try c.encode(timing, forKey: .timing)
    try c.encode(dawn, forKey: .dawn)
  }
}

extension TrialState {
  /// A skipped night's day, `yyyy-MM-dd`. An early build of D141 wrote the night's key as a date
  /// at local midnight: its noon, read in UTC, is that day for any zone within 12 hours of it.
  static func day(_ text: String) -> String? {
    if text.count == 10, text.split(separator: "-").count == 3 { return text }
    let iso = ISO8601DateFormatter()
    guard let date = iso.date(from: text) else { return nil }
    let day = DateFormatter()
    day.calendar = Calendar(identifier: .gregorian)
    day.timeZone = TimeZone(identifier: "UTC")
    day.locale = Locale(identifier: "en_US_POSIX")
    day.dateFormat = "yyyy-MM-dd"
    return day.string(from: date.addingTimeInterval(12 * 3600))
  }

  enum CodingKeys: String, CodingKey {
    case start, purchased, entitled, skipped, ended, warned, subscription
  }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.init()
    start = c.lossy(.start)
    purchased = c.lossy(.purchased, or: false)
    entitled = c.lossy(.entitled, or: true)
    skipped = Set(c.lossyArray(.skipped).compactMap(Self.day))
    warned = c.lossy(.warned)
    subscription = c.lossy(.subscription)
    // Fails toward what was stored (D141): an end that can't be read is an end, never the free
    // nights starting again.
    if c.contains(.ended), (try? c.decodeNil(forKey: .ended)) != true {
      ended = c.lossy(.ended) ?? .distantPast
    }
  }
}

extension Gap.Mode {
  /// Fixed: the gap stays where it is rather than following a rule this build doesn't know.
  public init(from decoder: Decoder) throws { self = try decoder.raw(or: .fixed) }
}

extension Gap {
  enum CodingKeys: String, CodingKey {
    case minutes, mode, target, pending, streak, eased, frozenThrough, tally, change, offered
    case history
  }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.init()
    minutes = c.lossy(.minutes, or: 0)
    mode = c.lossy(.mode, or: .fixed)
    // A buffer from before #144 had D76's one target; schema 4's step writes it in.
    target = c.lossy(.target, or: TollConfig.defaults.gap.cap)
    pending = c.lossy(.pending)
    streak = c.lossy(.streak, or: 0)
    eased = c.lossy(.eased, or: false)
    frozenThrough = c.lossy(.frozenThrough)
    tally = c.lossy(.tally, or: Tally())
    change = c.lossy(.change)
    offered = c.lossy(.offered, or: false)
    history = c.lossyArray(.history)
  }
}

extension Gap.Tally {
  enum CodingKeys: String, CodingKey { case week, nights, pausesInGap, screenTimeOff }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.init(week: c.lossy(.week))
    nights = c.lossySet(.nights)
    pausesInGap = c.lossy(.pausesInGap, or: 0)
    screenTimeOff = c.lossy(.screenTimeOff, or: false)
  }
}

extension Gap.Change {
  enum CodingKeys: String, CodingKey { case week, from, to, seen }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      week: try c.decode(Date.self, forKey: .week), from: try c.decode(Int.self, forKey: .from),
      to: try c.decode(Int.self, forKey: .to))
    seen = c.lossy(.seen, or: false)
  }
}

extension Helpers {
  enum CodingKeys: String, CodingKey { case on, breathMinutes, silent }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      on: c.lossy(.on, or: true), breathMinutes: c.lossy(.breathMinutes),
      silent: c.lossy(.silent, or: false))
  }
}
