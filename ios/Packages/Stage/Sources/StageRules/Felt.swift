import Pages
import Promises

/// The one place that says what a finger feels: a control that turned, or that went back.
public struct Felt: Sendable, Equatable {
  public private(set) var isRefusal = false
  private var count = 0

  public init() {}

  /// After the lock nothing is felt, whatever it is.
  public mutating func feel(isRefusal: Bool = false, atNight: Bool) {
    if atNight { return }
    count += 1
    self.isRefusal = isRefusal
  }
}

extension PageInput {
  /// Buttons, rows and page turns aren't, and neither is iPhone's own wheel, which does it itself.
  public var isFelt: Bool {
    switch self {
    case .toggle, .choose, .step: true
    default: false
    }
  }
}
