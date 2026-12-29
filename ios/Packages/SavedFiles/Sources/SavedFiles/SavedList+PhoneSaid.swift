import Promises

extension Saved {
  /// So that the first page says what it said last, and doesn't wait for iPhone.
  public static let phoneSaid = Saved(
    SavedFile(
      "phone-said.json", holds: "What iPhone last said this app may do",
      writer: .app, kept: .untilDeleted), .kept,
    ifUnsaved: .isLeft("iPhone is asked again at every opening"))

  static let phoneSaidRows: [Saved] = [phoneSaid]
}
