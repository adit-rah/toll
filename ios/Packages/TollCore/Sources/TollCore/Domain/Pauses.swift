import Foundation

extension Block {
  /// A block's own pauses (D136): how many a week, the wait before one, and how long it opens.
  /// Every block starts with the config's, as the shared pool had them. The night keeps the
  /// config's wait and minutes: only its count is the person's.
  public struct Pauses: Codable, Hashable, Sendable {
    /// 0: this block allows none.
    public var weekly: Int
    public var waitSeconds: Int
    public var minutes: Int

    public init(weekly: Int, waitSeconds: Int, minutes: Int) {
      self.weekly = weekly
      self.waitSeconds = waitSeconds
      self.minutes = minutes
    }

    public init(_ config: TollConfig = .defaults) {
      self.init(
        weekly: config.unlocks.max, waitSeconds: config.door.waitSeconds,
        minutes: config.door.minutes)
    }

    public var allowed: Bool { weekly > 0 }

    /// What a block may hold: the count inside the config's range, a wait and a length from its
    /// choices (else the default), and for the night the config's wait and length.
    public func fitted(night: Bool, config: TollConfig = .defaults) -> Pauses {
      let range = config.unlocks.weekly
      let defaults = Pauses(config)
      return Pauses(
        weekly: min(max(weekly, range.lowerBound), range.upperBound),
        waitSeconds: night || !config.door.waitChoices.contains(waitSeconds)
          ? defaults.waitSeconds : waitSeconds,
        minutes: night || !config.door.minuteChoices.contains(minutes)
          ? defaults.minutes : minutes)
    }
  }

  /// Its pauses as they run (D136).
  public func pauseRule(_ config: TollConfig = .defaults) -> Pauses {
    pauses.fitted(night: isSleep, config: config)
  }
}
