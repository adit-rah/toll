import Foundation

extension Copy {
  /// Turning Dusk off from Settings, and back on from Tonight or Settings (D141). Plain facts: what
  /// stops, what stays, and when it's back.
  public enum TurnOff {
    /// Only during the free nights: up to this many more nights off are skipped (D141, D146).
    public static func freeNights(_ skips: Int) -> String {
      skips == 1
        ? "Up to 1 night off won't use a free night."
        : "Up to \(skips) nights off won't use your free nights."
    }
    /// The sheet, when the length chosen goes past the skips left (D146).
    public static func skipsLeft(_ left: Int) -> String {
      switch left {
      case 0: "Nights off now use your free nights."
      case 1: "1 more night off doesn't count. After that, nights off use your free nights."
      default:
        "\(left) more nights off don't count. After that, nights off use your free nights."
      }
    }
    /// Tonight while off, once the skips are used up (D146): one sentence under "Back on …" (#284).
    /// The number keeps its word on its line at the largest sizes.
    public static func skipsUsed(_ free: Int) -> String {
      "Nights off now use your free nights: \(free)\u{00A0}left."
    }
    /// The one notification, on the day the skips run out (D146): plain, not urgent.
    public static let noticeTitle = "\(name) is still off"
    public static func noticeBody(_ free: Int) -> String {
      "From tonight, nights off use your free nights. \(free)\u{00A0}left."
    }
    public static let tonight = "Tonight"
  }
}
