import Foundation
import Pages
import Promises

public enum WindowLife {
  /// The small life moves on Tonight, when choosing a window and in Windows. Everywhere else the
  /// same picture is still.
  public static func moves(_ page: Page) -> Bool {
    page.id == .tonight || page.id == windows
      || page.id.rawValue.hasPrefix("window-")
      || page.parts.contains { if case .windows = $0 { true } else { false } }
  }

  /// Whether it really does: "Moving details" and Low Power Mode each stop it.
  public static func alive(_ pageMoves: Bool, movingDetails: Bool, lowPower: Bool) -> Bool {
    pageMoves && movingDetails && !lowPower
  }

  /// The page a touch and hold on the picture opens. Nil where it opens none: anywhere but Tonight,
  /// and at night, when Windows is closed.
  public static func held(_ page: Page, _ now: Snapshot) -> PageID? {
    page.id == .tonight && !LightLevel.of(page, now).isNight ? windows : nil
  }

  static let windows = PageID("windows")
}
