import Promises

/// What the app puts in a snapshot for these pages. It isn't saved here.
extension FactKey where Value == Bool {
  /// The plan's "Go outside" reads "Open the curtains" for someone who can't get out.
  public static var opensCurtains: Self { .init("plan.opensCurtains") }
}
