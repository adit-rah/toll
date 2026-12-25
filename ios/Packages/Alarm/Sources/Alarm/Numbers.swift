/// Every adjustable number of the alarm.
enum Numbers {
  /// How far ahead anything is said about the alarm, and one-morning changes are looked for.
  static let mornings = 7
  /// A Snapshot is used within these minutes of being read.
  static let oldSnapshotMinutes = 10.0
  static let secondAlarmMinutes = 5.0
  /// A weekday's repeating alarm is taken away for one changed morning. These many weeks after it are
  /// set one by one, so nobody has to open the app to be woken again.
  static let weeksWithoutTheApp = 12
}
