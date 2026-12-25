import Foundation

// Every stored type decodes lossily (`Lossy.swift`): a missing key takes its default, so adding a
// field never makes an existing file unreadable, and a value that can't be read falls back or is
// dropped on its own. Only what identifies a thing (an id, a place's centre, a window's times) is
// required; without it the element is dropped, never the file.

extension SavedLock {
  enum CodingKeys: String, CodingKey {
    case blocks, places, presence, location, pending, pendingPlaces, door, doorAskedAt
    case doorAskedFor, supplies, setupFinishedAt, runtime, screenTimeAllowed, offs
  }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.init()
    blocks = c.lossyArray(.blocks)
    places = c.lossyArray(.places)
    presence = c.lossyMap(.presence)
    location = c.lossy(.location, or: .places)
    pending = c.lossyMap(.pending)
    pendingPlaces = c.lossyMap(.pendingPlaces)
    door = c.lossy(.door)
    doorAskedAt = c.lossy(.doorAskedAt)
    doorAskedFor = c.lossy(.doorAskedFor)
    supplies = c.lossyMap(.supplies)
    setupFinishedAt = c.lossy(.setupFinishedAt)
    runtime = c.lossy(.runtime, or: RuntimeState())
    screenTimeAllowed = c.lossy(.screenTimeAllowed)
    offs = c.lossyArray(.offs)
  }

  public func encode(to encoder: Encoder) throws { try encode(to: encoder, runtime: runtime) }

  /// With `runtime` as its keeper writes it: a host's own values may sit in the same object.
  public func encode(to encoder: Encoder, runtime: some Encodable) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(blocks, forKey: .blocks)
    try c.encode(places, forKey: .places)
    try c.encode(presence, forKey: .presence)
    try c.encode(location, forKey: .location)
    try c.encode(pending, forKey: .pending)
    try c.encode(pendingPlaces, forKey: .pendingPlaces)
    try c.encodeIfPresent(door, forKey: .door)
    try c.encodeIfPresent(doorAskedAt, forKey: .doorAskedAt)
    try c.encodeIfPresent(doorAskedFor, forKey: .doorAskedFor)
    try c.encode(supplies, forKey: .supplies)
    try c.encodeIfPresent(setupFinishedAt, forKey: .setupFinishedAt)
    try c.encode(runtime, forKey: .runtime)
    try c.encodeIfPresent(screenTimeAllowed, forKey: .screenTimeAllowed)
    try c.encode(offs, forKey: .offs)
  }
}

extension RuntimeState {
  enum CodingKeys: String, CodingKey {
    case active, lastEnd, clockAnchor, scheduledWindows, scheduledDoor, clockJump
    case alwaysSince
  }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.init()
    active = c.lossyMap(.active)
    lastEnd = c.lossyMap(.lastEnd)
    clockAnchor = c.lossy(.clockAnchor)
    // All or nothing: a partial list would leave a schedule unregistered; nil registers them again.
    scheduledWindows = c.lossy(.scheduledWindows)
    scheduledDoor = c.lossy(.scheduledDoor)
    clockJump = c.lossy(.clockJump)
    alwaysSince = c.lossy(.alwaysSince)
  }
}

extension ClockJump {
  enum CodingKeys: String, CodingKey { case from, to }

  /// Both or nothing: a jump without its anchor or its time guards nothing.
  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      from: try c.decode(ClockAnchor.self, forKey: .from), to: try c.decode(Date.self, forKey: .to))
  }
}

extension UnlockSupply {
  enum CodingKeys: String, CodingKey { case spent, week, used }

  /// A supply from before D67 has no week, so it starts the current one full.
  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.init()
    spent = c.lossy(.spent, or: 0)
    week = c.lossy(.week)
    used = c.lossy(.used, or: 0)
  }
}

extension Block {
  enum CodingKeys: String, CodingKey {
    case id, name, kind, place, schedule, apps, appCount, categoryCount, isOn, onlyAtPlace
    case pauses, keptOpen, keptOpenCount
  }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      id: try c.decode(BlockID.self, forKey: .id),
      name: c.lossy(.name, or: ""),
      kind: c.lossy(.kind, or: .other),
      place: c.lossy(.place),
      schedule: try c.decode(WeeklySchedule.self, forKey: .schedule),
      apps: c.lossy(.apps),
      appCount: c.lossy(.appCount, or: 0),
      categoryCount: c.lossy(.categoryCount, or: 0),
      keptOpen: c.lossy(.keptOpen),
      keptOpenCount: c.lossy(.keptOpenCount, or: 0),
      isOn: c.lossy(.isOn, or: true),
      onlyAtPlace: c.lossy(.onlyAtPlace, or: false),
      pauses: c.lossy(.pauses, or: Pauses()))
  }
}

extension Block.Pauses {
  enum CodingKeys: String, CodingKey { case weekly, waitSeconds, minutes }

  /// A part that can't be read takes the default every block started with (D136).
  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    let defaults = Block.Pauses()
    self.init(
      weekly: c.lossy(.weekly, or: defaults.weekly),
      waitSeconds: c.lossy(.waitSeconds, or: defaults.waitSeconds),
      minutes: c.lossy(.minutes, or: defaults.minutes))
  }
}

extension Block.Kind {
  /// A kind from a newer build is a plain block: the Sleep block's kind never changes.
  public init(from decoder: Decoder) throws { self = try decoder.raw(or: .other) }
}

extension LocationMode {
  /// Hours alone: nothing paid depends on a place this build can't name (D37).
  public init(from decoder: Decoder) throws { self = try decoder.raw(or: .scheduleOnly) }
}

extension WeeklySchedule {
  enum CodingKeys: String, CodingKey { case rules }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    let rules: [Rule] = c.lossyArray(.rules)
    guard !rules.isEmpty else {
      throw DecodingError.dataCorruptedError(
        forKey: .rules, in: c, debugDescription: "no rule could be read")
    }
    self.init(rules: rules)
  }
}

extension WeeklySchedule.Rule {
  enum CodingKeys: String, CodingKey { case days, window }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    let days: Set<Weekday> = c.lossySet(.days)
    guard !days.isEmpty else {
      throw DecodingError.dataCorruptedError(
        forKey: .days, in: c, debugDescription: "no day could be read")
    }
    self.init(days: days, window: try c.decode(TimeWindow.self, forKey: .window))
  }
}

extension Place {
  enum CodingKeys: String, CodingKey { case id, name, latitude, longitude, radiusMeters }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      id: try c.decode(PlaceID.self, forKey: .id),
      name: c.lossy(.name, or: ""),
      latitude: try c.decode(Double.self, forKey: .latitude),
      longitude: try c.decode(Double.self, forKey: .longitude),
      radiusMeters: c.lossy(.radiusMeters, or: LockConfig.defaults.home.radiusMeters))
  }
}

extension Door {
  enum CodingKeys: String, CodingKey {
    case waitEndsAt, openedAt, expiresAt, block, waitSeconds, minutes
  }

  /// A pause from before D136 has no block: it lifts every block, as it did when it started.
  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.init(waitEndsAt: try c.decode(Date.self, forKey: .waitEndsAt))
    openedAt = c.lossy(.openedAt)
    expiresAt = c.lossy(.expiresAt)
    block = c.lossy(.block)
    waitSeconds = c.lossy(.waitSeconds)
    minutes = c.lossy(.minutes)
  }
}
