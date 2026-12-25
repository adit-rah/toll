/// The plan as a page may know it. Only `notMade` means there's none: setting one up is for that
/// and nothing else.
public enum PlanState: Sendable, Equatable {
  case notMade
  /// Not in yet. It fills in by itself.
  case reading
  /// There is one, or may be, and it can't be read just now. It's tried again at each return to
  /// the app.
  case unreadable
  case here(Plan)
}
