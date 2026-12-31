import Promises

extension PageID {
  public static let lockNow = PageID("lock-now")
  public static let goodnight = PageID("goodnight")
  public static let tonightWhy = PageID("tonight-why")
  public static let lockLater = PageID("lock-later")
  public static let lockLaterTime = PageID("lock-later-time")
  public static let skipTonight = PageID("skip-tonight")
  public static let endEarly = PageID("end-early-lock")
  public static let sleepInDay = PageID("sleep-in-day")
  /// What was written last night for today.
  public static let todaysTasks = PageID("todays-tasks")
  public static let fullWeek = PageID("full-week")

  // Drawn by other parts.
  static let lockedApps = PageID("locked-apps")
  static let unlockReasons = PageID("unlock")
  static let unlocked = PageID("unlocked")
  static let cantSleep = PageID("cant-sleep")
  static let writeTasks = PageID("tasks")
  static let freeTime = PageID("free-time")
  static let addFreeTime = PageID("add-free-time")
  static let alarmTime = PageID("alarm-time")
  static let snag = PageID("snag")
  static let tellUs = PageID("tell-us")
  static let weeklyReview = PageID("sunday")
}
