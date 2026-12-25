import Promises

extension PageID {
  /// Whichever friend was tapped last, or the first one when nobody was.
  public static let oneFriend = PageID("friend")
  static let sentToFriend = PageID("friend-sent")
  static let moreForFriend = PageID("friend-more")
  /// "Sam says go to bed." For whoever says so now.
  public static let goToBed = PageID("go-to-bed")
  /// The goodnight after a lock, for someone who says it by a tap.
  public static let sayGoodnight = PageID("say-goodnight")
  static let turnInTogether = PageID("turn-in")
  public static let turnInAsk = PageID("turn-in-ask")
  /// At the time two friends agreed on, once apps are locked.
  public static let turnedIn = PageID("turned-in")
  static let lendWindow = PageID("lend-window")
  static let giveWindow = PageID("give-window")
  public static let lentToYou = PageID("window-lent")
  public static let givenToYou = PageID("window-given")
  public static let friendsSettings = PageID("friends-settings")
  static let lightOutTime = PageID("light-out-time")
  static let whoShowsFirst = PageID("who-shows-first")
  static let friendOptions = PageID("friend-options")
  static let friendName = PageID("friend-name")
  static let stopWithFriend = PageID("friend-stop")
  public static let stayingSafe = PageID("staying-safe")
  static let turnFriendsOff = PageID("friends-off")

  // Drawn by other parts.
  static let invite = PageID("invite")
  static let yourWindow = PageID("yourWindow")
  static let friendsFull = PageID("friendsFull")
}
