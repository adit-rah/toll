/// How the page on show would leave.
public struct Leaving: Sendable, Equatable {
  public var motion: Motion
  public var back: Bool

  public init(_ motion: Motion, back: Bool) {
    self.motion = motion
    self.back = back
  }
}

/// A page leaves by what it last heard. A change that brings another movement waits until the page on
/// show has heard it, so the page going and the page coming move by the one rule. Without the wait the
/// old page kept the movement it arrived by, and slid off under words that were fading in.
public struct Handover<Change> {
  private var waiting: Change?

  public init() {}

  /// The change back, to be made now, where the page on show has nothing new to hear.
  public mutating func ask(_ change: Change, as next: Leaving, heard: Leaving) -> Change? {
    waiting = next == heard ? nil : change
    return next == heard ? change : nil
  }

  /// The page on show has heard. What was waiting for it, once.
  public mutating func take() -> Change? {
    defer { waiting = nil }
    return waiting
  }
}
