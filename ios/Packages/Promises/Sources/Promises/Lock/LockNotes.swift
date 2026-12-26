/// What the lock wrote down, read together.
public struct LockNotes: Sendable {
  public let usual: UsualHours?
  public let rules: NightRules
  public let daytime: [DaytimeLock]
  public let nights: [NightRecord]
  public let places: [SavedPlace]

  public init(
    usual: UsualHours?, rules: NightRules, daytime: [DaytimeLock], nights: [NightRecord],
    places: [SavedPlace]
  ) {
    self.usual = usual
    self.rules = rules
    self.daytime = daytime
    self.nights = nights
    self.places = places
  }
}

extension LockPart {
  /// For a lock that reads its file at every question.
  public func notes() -> LockNotes {
    LockNotes(
      usual: usual(), rules: rules(), daytime: daytime(), nights: nights(), places: places())
  }
}
