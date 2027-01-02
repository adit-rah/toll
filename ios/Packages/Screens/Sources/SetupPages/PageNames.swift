import Promises

extension PageID {
  public static let setup = PageID("setup")
  /// Where an earlier version asked for times first. Only a saved file says it.
  static let sleepTimes = PageID("setup-sleep")
  static let keepsUp = PageID("setup-keeps-up")
  static let howOften = PageID("setup-how-often")
  static let notTreated = PageID("setup-trouble")
  static let aboutCBTI = PageID("setup-cbt-i")
  static let intoBed = PageID("setup-bed")
  /// Whether Apple Health fills their times in, or they do.
  static let askTimes = PageID("setup-when")
  static let foundTimes = PageID("setup-found")
  static let typeTimes = PageID("setup-times")
  static let weekendTimes = PageID("setup-weekends")
  /// For whoever leaves their sleep alone: when apps lock and unlock, and no word about sleep.
  static let lockTimes = PageID("setup-lock-times")
  /// The same for whoever's days differ: each night of the week, and one of them.
  static let lockDays = PageID("setup-lock-days")
  static let lockDay = PageID("setup-lock-day")
  static let daySleep = PageID("setup-day")
  static let whichApps = PageID("setup-apps")
  static let noAccess = PageID("setup-no-access")
  /// What the app may do for them, each with iPhone's own question behind it.
  static let offers = PageID("setup-offers")
  static let firstPlan = PageID("setup-plan")
  static let pastLock = PageID("setup-late")
  /// After "Start", for whoever had a lock already.
  static let started = PageID("setup-started")
  /// Tonight opens it, on the first evening. An earlier version had it as a step.
  public static let firstWindow = PageID("setup-window")
  /// For Tonight to open on the second evening.
  public static let widgetOffer = PageID("setup-widget")
  static let widgetSteps = PageID("setup-widget-steps")
  /// Settings opens this one too.
  public static let justTheLock = PageID("just-the-lock")

  // Drawn by others.
  static let goodnight = PageID("goodnight")
}
