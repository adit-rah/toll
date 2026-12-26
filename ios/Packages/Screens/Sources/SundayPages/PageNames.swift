import Promises

extension PageID {
  public static let sunday = PageID("sunday")
  /// What held, when free time was told before it.
  public static let sundayHeld = PageID("sunday-held")
  public static let sundayAwake = PageID("sunday-awake")
  public static let sundayNext = PageID("sunday-next")
  public static let sundayDone = PageID("sunday-done")
  public static let askSooner = PageID("ask-sooner")
  /// "Something isn't working" opens it from anywhere.
  public static let notWorking = PageID("not-working")
  public static let dayTwentyEight = PageID("day-28")
  public static let weekTwelve = PageID("week-12")
  public static let month = PageID("month")

  // Drawn by other parts.
  static let yourPlan = PageID("your-plan")
  static let planSoFar = PageID("plan-so-far")
  static let offer = PageID("offer")
  static let nightLock = PageID("night-lock")
  static let howSleepWorks = PageID("how-sleep-works")
  static let helpWithSleep = PageID("help-with-sleep")
  static let somethingChanged = PageID("something-changed")
}
