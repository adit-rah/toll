/// What counts as a yes. One place, so a limit changes once.
public enum Limits {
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
}
