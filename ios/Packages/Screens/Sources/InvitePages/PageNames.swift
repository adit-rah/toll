import Promises

extension PageID {
  public static let invite = PageID("invite")
  public static let joining = PageID("joining")
  public static let hung = PageID("hung")
  public static let yourWindow = PageID("yourWindow")
  public static let shareWindow = PageID("shareWindow")
  public static let friendsFull = PageID("friendsFull")
  /// Pages other parts of Friends draw. The shop draws the free window.
  static let oneFriend = PageID("friend")
  static let freeWindow = PageID("freeWindow")
}
