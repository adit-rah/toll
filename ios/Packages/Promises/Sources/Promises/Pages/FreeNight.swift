/// How much free time one evening had before apps shut.
public struct FreeNight: Sendable, Equatable {
  public let night: Night
  public let minutes: Int

  public init(_ night: Night, minutes: Int) {
    self.night = night
    self.minutes = minutes
  }
}
