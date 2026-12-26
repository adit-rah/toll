import Promises

extension PageID {
  public static let canUse = PageID("can-use")
  public static let pause = PageID("pause")
  /// Shown once, after a pause with no end.
  public static let pausedOpen = PageID("paused-open")
  public static let whatsChanged = PageID("something-changed")
  public static let ill = PageID("ill")
  public static let away = PageID("away")
  public static let awayDay = PageID("away-day")
  public static let workedOut = PageID("worked-out")
  static let known = PageID("known")
  public static let deleteEverything = PageID("delete-everything")
  /// How the deleting went. The app opens on it while something is left.
  public static let deleting = PageID("deleting")
  public static let notifications = PageID("notifications")
  public static let editHome = PageID("edit-home")
  public static let about = PageID("about")
  public static let money = PageID("money")

  // Drawn by other parts.
  static let factsFrom = PageID("facts-from")
  static let lockedApps = PageID("locked-apps")
  static let lockTimes = PageID("lock-times")
  static let typeTimes = PageID("setup-times")
  static let keepsUp = PageID("setup-keeps-up")
  static let setup = PageID("setup")
  static let freeTime = PageID("free-time")
  static let windows = PageID("windows")
  static let friendSettings = PageID("friends-settings")
  static let helpWithSleep = PageID("help-with-sleep")
  static let healthCheck = PageID("health-check")
  static let justTheLock = PageID("just-the-lock")
  static let tellUs = PageID("tell-us")
  static let newBaby = PageID("new-baby")
  static let hardTime = PageID("hard-time")
  static let shifts = PageID("shifts")
  static let somethingBig = PageID("something-big")
  static let ramadan = PageID("ramadan")
  static let tests = PageID("tests")
  static let workCalendar = PageID("work-calendar")
  static let tasksList = PageID("tasks-list")
}
