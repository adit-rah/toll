import Promises

extension PageID {
  public static let sunday = PageID("sunday")
  public static let sundayAwake = PageID("sunday-awake")
  public static let sundayNext = PageID("sunday-next")
  /// The week, after the page on free time.
  public static let sundayWeek = PageID("sunday-week")
  public static let sundayUnlocks = PageID("sunday-unlocks")
  /// The same question, opened from home.
  public static let askUnlocks = PageID("ask-unlocks")
  public static let sundayDone = PageID("sunday-done")
  public static let askSooner = PageID("ask-sooner")
  /// "Something isn't working" opens it from anywhere.
  public static let notWorking = PageID("not-working")
  public static let dayTwentyEight = PageID("day-28")
  public static let weekTwelve = PageID("week-12")
  public static let month = PageID("month")

  // Drawn by other parts.
  static let yourPlan = PageID("your-plan")
  static let doctorNotes = PageID("doctor-notes")
  static let planSoFar = PageID("plan-so-far")
  static let offer = PageID("offer")
  static let nightLock = PageID("night-lock")
  static let tests = PageID("tests")
  static let whereTodayWent = PageID("where-today-went")
  static let howSleepWorks = PageID("how-sleep-works")
  static let helpWithSleep = PageID("help-with-sleep")
  static let somethingChanged = PageID("something-changed")
}
