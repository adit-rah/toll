/// Every adjustable number of the alarm.
enum Numbers {
  /// How far ahead the page can say an alarm is on, and one-morning changes are looked for.
  static let nightsAhead = 8
  static let secondAlarmMinutes = 5.0
  /// A weekday's repeating alarm is taken away for one changed morning. These many weeks after it are
  /// set one by one, so nobody has to open the app to be woken again.
  static let weeksWithoutTheApp = 4
}
