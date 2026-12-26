import Promises

extension Saved {
  public static let guesses = Saved(
    SavedFile(
      "guesses.json",
      holds: "Each evening\u{2019}s guess at your sleep and waking times, and how it went",
      writer: .app, kept: .untilDeleted, aboutHealth: true), .kept)

  static let guessRows: [Saved] = [guesses]
}
