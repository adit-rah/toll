/// When one of Apple's own sheets may come up: once whatever iPhone was showing has really gone. A list
/// that came up over a question still leaving the screen wasn't shown, and the tap was lost.
public struct SheetTurn: Sendable {
  public enum Say: Sendable, Equatable { case wait, show, giveUp }

  /// Milliseconds between two looks at the screen.
  public static let pause = 50
  /// So many free looks in a row. Something that was there leaves in more than one movement.
  static let free = 2
  static let freeAfterBusy = 6
  /// Nobody waits longer than this for a screen that never is.
  static let most = 100

  private var inARow = 0
  private var looks = 0
  private var wasBusy = false

  public init() {}

  /// `isFree` while the app is in front and nothing is coming or going on it.
  public mutating func looked(isFree: Bool) -> Say {
    looks += 1
    inARow = isFree ? inARow + 1 : 0
    if !isFree { wasBusy = true }
    if inARow >= (wasBusy ? Self.freeAfterBusy : Self.free) { return .show }
    return looks >= Self.most ? .giveUp : .wait
  }
}
