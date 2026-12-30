import Pages
import Promises

/// A drag to the right, from anywhere on a page. It does what the page's arrow or cross does, so a
/// thumb that can't get to the corner never has to.
public struct BackDrag: Sendable, Equatable {
  /// How far the finger has gone from where it came down.
  public let across: Double
  public let down: Double
  /// How fast it's going across, in points a second. Below zero it has turned back.
  public let speed: Double

  public init(across: Double, down: Double, speed: Double = 0) {
    self.across = across
    self.down = down
    self.speed = speed
  }

  /// Only a page with an arrow or a cross. One that closes at a tap anywhere has that already.
  public static func leads(from page: Page) -> Bool {
    switch page.wayOut {
    case .back, .close: true
    case .anywhere, nil: false
    }
  }

  /// Whether a finger that has just started to move is doing this, and not scrolling or tapping.
  public var begins: Bool {
    across >= StageNumbers.dragBackBegins && across > abs(down) * StageNumbers.dragBackSlant
  }

  /// Whether letting go here leaves the page: far enough, or quick, and never on the way back.
  public func leaves(width: Double) -> Bool {
    guard across > abs(down), speed >= -StageNumbers.dragBackTurned else { return false }
    let quick = speed >= StageNumbers.dragBackFlick && across >= StageNumbers.dragBackShortest
    return quick || across >= width * StageNumbers.dragBackShare
  }

  /// How far the page moves with the finger. It stays put wherever a page may not slide.
  public func moved(_ settings: MoveSettings) -> Double {
    Movement.push.motion(settings).shape == .push ? max(0, across) : 0
  }
}

extension PageInput {
  /// Sent by a finger on something, and not by typing, a wheel or iPhone.
  public var isTouch: Bool {
    switch self {
    case .tap, .toggle, .choose, .step, .move: true
    case .type, .time, .day, .answered, .choseApps, .failed, .heard, .leftAlone: false
    }
  }
}

extension Part {
  /// Whether a finger going sideways on it belongs to the part, so the page leaves it alone.
  public var keepsDrags: Bool {
    switch self {
    case .dragToLock, .timePicker, .dayPicker, .chart, .timeBar, .dayBar, .field: true
    case .windows(_, _, _, let showing): showing == .strip
    default: false
    }
  }
}
