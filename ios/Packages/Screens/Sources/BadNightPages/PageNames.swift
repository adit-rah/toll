import Promises

extension PageID {
  public static let howSlept = PageID("how-slept")
  public static let planForToday = PageID("plan-for-today")
  public static let nap = PageID("nap")
  /// Asked before anyone is told that their plan needs no more changes.
  public static let sleepyByDay = PageID("sleepy-by-day")
  /// Drawn by the plan's questions.
  static let askAfterEightWeeks = PageID("ask-kept")

  // Drawn by other parts.
  static let healthSigns = PageID("signs-when-sleepy")
  static let widgetSteps = PageID("setup-widget-steps")
}
