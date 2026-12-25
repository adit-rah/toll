import Promises

extension Saved {
  public static let evening = Saved(
    SavedFile(
      "evening.json", holds: "Your tasks for tomorrow and how free time went", writer: .app,
      kept: .untilDeleted), .kept)

  static let freeTimeRows: [Saved] = [evening]
}
