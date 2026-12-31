/// Every adjustable number of these pages.
enum Numbers {
  /// How long "Undo" is offered.
  static let undoSeconds = 60.0
  /// How long after a time was saved the page still says the plan didn't take it.
  static let refusalSeconds = 60.0

  // The same as the widget's, which a test of Tonight walks a day to prove.
  static let shortNightMinutes = 300
  static let goOutsideUntilMinutes = 10
  /// A time to go outside later than this after waking is another morning's.
  static let sameMorningSeconds = 16.0 * 3600
}
