import Promises

extension PageID {
  /// Every test, the one that's on first.
  public static let tests = PageID("tests")
  public static let testInvitation = PageID("test-invitation")
  static let testChoose = PageID("test-choose")
  static let testMore = PageID("test-more")
  static let testStart = PageID("test-start")
  public static let testRunning = PageID("test-running")
  static let testEnded = PageID("test-ended")
  public static let testReady = PageID("test-ready")
  static let testNights = PageID("test-nights")
  static let testKeep = PageID("test-keep")
  /// What today asks for, from the widget.
  public static let testToday = PageID("test-today")

  // Drawn by another part.
  static let healthCheck = PageID("health-check")
}
