@testable import SavedFiles

extension Writer {
  static let guessWriters: [Writer] = [
    Writer("Packages/Start/Sources/StartKeepers/Parts/GuessKeeper.swift", 1, ["kept/guesses.json"]),
    // Opens it for the developers' page, which only reads.
    Writer("Packages/Next/Sources/Next/DeveloperPage.swift", 1, []),
  ]
}
