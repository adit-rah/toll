import Foundation
import Pages
import Promises

public enum WindowLife {
  /// A page's view is alive wherever it's seen, in setup as on Tonight, and goes on from page to page.
  /// From the lock to the unlock nothing moves.
  public static func moves(_ light: LightLevel) -> Bool { !light.isNight }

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
