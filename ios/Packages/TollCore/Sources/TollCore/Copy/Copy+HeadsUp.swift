import Foundation

extension Copy {
  /// The one notification before each night (D68, #104), its card on Tonight and its Settings row.
  /// Plain words (D65): the hours are "your night", never a window or a bedtime.
  public enum HeadsUp {
    /// Before the lock, which starts the gap before bed (D76).
    public static func title(minutes: Int) -> String { "Apps lock in \(minutes) min" }
    /// The lock to wake, as moon start – end sun puts it.
    public static func body(start: String, end: String) -> String { "\(start) – \(end)" }
    /// Added on a night whose lock moved from the night before (D135): "45 min before sleep, was 30".
    public static func moved(_ minutes: Int, was: Int) -> String {
      "\(minutes) min before sleep, was \(was)"
    }
  }
}
