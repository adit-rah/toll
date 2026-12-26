import Alarm
import Promises
import Words

/// What's kept: that the calendar was turned down here, before iPhone was ever asked.
extension OwnKey where Value == Night {
  static var calendarSaidWeek: Self { .init("calendarSaidWeek") }
}

extension OwnKey where Value == Bool {
  static var calendarDeclined: Self { .init("calendarDeclined") }
}

extension OwnState {
  public static let calendarPart = "calendarDeclined"

  public static let calendarSaidPart = "calendarSaid"

  /// The full week that was put away, by its Monday. The part that keeps it fills it in.
  public var calendarSaidWeek: Night? {
    get { self[.calendarSaidWeek] }
    set { self[.calendarSaidWeek] = newValue }
  }

  /// Whether they said no here. The part that keeps it fills it in.
  public var calendarDeclined: Bool? {
    get { self[.calendarDeclined] }
    set { self[.calendarDeclined] = newValue }
  }

  /// Whoever carries out `AppCommand.own` calls this. False when the command is another part's.
  public mutating func keepCalendarAnswer(_ command: OwnCommand) -> Bool {
    guard let declined = command.read(as: Bool.self, for: Self.calendarPart) else { return false }
    self[.calendarDeclined] = declined
    return true
  }
}

extension Snapshot {
  /// True while the calendar has never been answered, here or on iPhone's own page.
  public var mayAskForCalendar: Bool {
    allowed[.calendar] == nil && own[.calendarDeclined] != true
  }

  /// An alarm set for one morning, earlier than apps usually unlock on it: the one sign of an early
  /// start there is without a calendar.
  public var hasAnEarlyStart: Bool {
    guard let once = own[.alarm]?.once, let time = once.time,
      let usual = usual?.byWeekday[once.night.weekday(in: calendar)]
    else { return false }
    return time < usual.unlock
  }

  /// The hours of the night before a morning, as they are now.
  func hours(before morning: Int) -> UsualHours.Hours? {
    usual?.byWeekday[evening(before: morning)]
  }

  /// 1 is Sunday, so the evening before Monday is Sunday's.
  func evening(before morning: Int) -> Int { (morning + 5) % 7 + 1 }
}
