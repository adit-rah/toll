import Promises

extension PageID {
  /// Someone has something to say to us.
  public static let tellUs = PageID("tell-us")
  /// After setup, once: may we ask in a week?
  public static let askInvite = PageID("ask-invite")
  /// The messages open it by their own name for the question.
  public static let askAbout = PageID("ask-about")
  static let askChange = PageID("ask-change")
  static let askTalk = PageID("ask-talk")
  /// Everything we'd get, before it goes.
  static let allWeGet = PageID("all-we-get")
}
