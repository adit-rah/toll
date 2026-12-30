/// How the page on show would leave, and what it leaves as.
public struct Leaving: Sendable, Equatable {
  public var motion: Motion
  public var back: Bool
  /// How many controls have been turned on pages so far. The one that turned the page is seen turned
  /// before it goes.
  public var turned: Int

  public init(_ motion: Motion, back: Bool, turned: Int = 0) {
    self.motion = motion
    self.back = back
    self.turned = turned
  }
}

/// A page leaves as it was last drawn. A change that brings another movement, or comes with a control
/// just turned, waits until the page on show has been drawn with it, so the page going and the page
/// coming move by the one rule. Without the wait the old page kept the movement it arrived by, and
/// slid off under words that were fading in.
public struct Handover<Change> {
  private var waiting: Change?
  private var heard: Leaving?

  public init() {}

  /// The change back, to be made now, where the page on show has nothing new to hear.
  public mutating func ask(_ change: Change, as next: Leaving) -> Change? {
    waiting = next == heard ? nil : change
    return next == heard ? change : nil
  }

  /// The page on show has been drawn as this. What was waiting for it, once.
  public mutating func take(_ heard: Leaving) -> Change? {
    self.heard = heard
    defer { waiting = nil }
    return waiting
  }
}
