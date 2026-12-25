import Promises

extension Saved {
  /// What the Home Screen's widget reads in place of the plan's file and the lock's.
  public static let widgetDay = Saved(
    SavedFile(
      "widget-day.json", holds: "The next week's lines and times, for the widget", writer: .app,
      kept: .whileTrue), .kept)
  public static let widgetAnswer = Saved(
    SavedFile(
      "widget-answer.json", holds: "Whether apps are locked, and until when, for the widget",
      writer: .lock, kept: .whileTrue), .kept, opens: .always)
  static let widgetDrawing = Saved(
    SavedFile(
      "evening", holds: "The widget's pictures of the hours to come, which iPhone holds",
      writer: .app, kept: .whileTrue), .widget)

  static let widgetRows: [Saved] = [widgetDay, widgetAnswer, widgetDrawing]
}
