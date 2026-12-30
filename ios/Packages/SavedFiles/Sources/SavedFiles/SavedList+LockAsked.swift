import Promises

extension Saved {
  /// So that closing the app in between loses nothing: the next opening finishes it.
  public static let lockAsked = Saved(
    SavedFile(
      "asked.json", holds: "What you just asked of the lock, until it has done it",
      writer: .app, kept: .whileTrue), .kept)

  static let lockAskedRows: [Saved] = [lockAsked]
}
