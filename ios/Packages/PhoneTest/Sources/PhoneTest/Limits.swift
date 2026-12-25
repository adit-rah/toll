/// What counts as a yes. One place, so a limit changes once.
public enum Limits {
  public static let urgentTries = 10
  public static let onTimeNights = 3
  /// The app counts as closed for a moment if it wasn't in front this close to it.
  public static let closedSeconds = 600.0
  public static let widgetSlowMilliseconds = 2000
  public static let alarms = 20
  /// A Stop tap later than this can't tell a late ring from a slow thumb.
  public static let alarmStopSeconds = 60
  public static let widgetTaps = 150
  public static let widgetFailures = 3
  public static let refreshes = 20
  public static let refreshSeconds = 300
  public static let fiveTimes = 5
  public static let fiveOnTimeSeconds = 60
  /// Late means the phone was in use and apps stayed as they were for longer than this.
  public static let lateSeconds = 120
  public static let appsToOpen = 3
  public static let quietNotes = 3
  public static let placeWalks = 10
  public static let monitorWakes = 10
  static let readings = 20
  static let wakes = 10
  /// The lock set for the night the clocks go back, and how late an end may be.
  static let clocksBackLock = 15
  static let lateMinutes = 2
}
