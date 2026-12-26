import Promises

extension PageID {
  /// The shop. Held pictures, Settings and "Save it for later" open it.
  public static let windows = PageID("windows")
  static let windowView = PageID("window-view")
  static let everyWindow = PageID("window-every")
  /// The free one: nights have earned it, or a first friend brought it.
  public static let freeWindow = PageID("freeWindow")
  /// A gift that was paid for and has no friend to go to.
  public static let giftUnsent = PageID("gift-unsent")
  /// What "Restore purchase" opens, after sending `.window(.restore)`.
  public static let restoredWindows = PageID("windows-restored")
}
