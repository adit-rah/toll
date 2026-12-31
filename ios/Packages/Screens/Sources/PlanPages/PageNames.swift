import Promises

extension PageID {
  public static let yourPlan = PageID("your-plan")
  public static let planSoFar = PageID("plan-so-far")

  /// Home and the messages open a line's page by this name.
  public static func why(_ kind: PlanLineKind) -> PageID { PageID("why-\(kind.rawValue)") }
  /// What a card used, where the card isn't about one line.
  static let usedSleep = PageID("used-sleep")
  static let usedCoffee = PageID("used-coffee")
  static func change(_ kind: PlanLineKind) -> PageID { PageID("change-\(kind.rawValue)") }

  // Drawn by other parts.
  static let alarmTime = PageID("alarm-time")
  static let factsFrom = PageID("facts-from")
  static let freeTime = PageID("free-time")
  static let howSleepWorks = PageID("how-sleep-works")
  static let nightLock = PageID("night-lock")
  static let notWorking = PageID("not-working")
  static let setup = PageID("setup")
  static let typeTimes = PageID("setup-times")
  static let whereTodayWent = PageID("where-today-went")
}

extension PlanLineKind {
  /// The lines whose time is chosen on a page here. The rest are chosen where their own part is.
  static let pickedHere: [PlanLineKind] = [
    .goOutside, .lastCoffee, .dimLights, .tomorrowsTasks, .reminder,
  ]

  /// Where "Change this time" goes.
  var changePage: PageID {
    switch self {
    case .lock, .unlock: .nightLock
    case .alarm: .alarmTime
    case .freeTime: .freeTime
    case .goOutside, .lastCoffee, .dimLights, .tomorrowsTasks, .reminder: .change(self)
    }
  }

  /// The lock and the wake-up are the night itself, so they can't be taken out.
  var canBeTakenOut: Bool { self != .lock && self != .unlock }
}
