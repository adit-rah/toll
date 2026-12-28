import Promises

extension Saved {
  public static let lockFeel = Saved(
    SavedFile(
      "lock-feel.json", holds: "Whether locking vibrates and plays a note", writer: .app,
      kept: .untilDeleted), .kept)

  static let lockFeelRows: [Saved] = [lockFeel]
}
