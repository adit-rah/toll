/// One night, looking back.
public struct PastNight: Sendable, Equatable {
  public let night: Night
  /// Nil is not known: nobody wrote it down. Never show that as a night without a lock.
  public let record: NightRecord?

  public init(_ night: Night, _ record: NightRecord?) {
    self.night = night
    self.record = record
  }
}
