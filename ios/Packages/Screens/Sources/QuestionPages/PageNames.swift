import Promises

extension PageID {
  // The messages open a question by the message's own name.
  public static let askCoffee = PageID("ask-coffee")
  public static let askWakes = PageID("ask-wakes")
  public static let askOutside = PageID("ask-outside")
  public static let askLeaving = PageID("ask-leaving")
  static let leavingWeekdays = PageID("leaving-weekdays")
  static let leavingWeekends = PageID("leaving-weekends")
  /// Named as its message is, so that "Not now" here counts there.
  public static let moreOrSteadier = PageID("ask-wantsMore")
  public static let askAsFar = PageID("ask-as-far")
  public static let askKept = PageID("ask-kept")
  public static let offer = PageID("offer")
  public static let askLeaveOpen = PageID("ask-leave-open")
  public static let askFewerNights = PageID("ask-fewer-nights")

  // Drawn by other parts.
  static let alarmTime = PageID("alarm-time")
  static let notWorking = PageID("not-working")
}
