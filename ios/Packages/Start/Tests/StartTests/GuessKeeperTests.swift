import Foundation
import Guess
import Promises
import SavedFiles
import Testing

@testable import StartKeepers

@MainActor struct GuessKeeperTests {
  private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
  private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return calendar
  }()
  private let start = Date(timeIntervalSince1970: 1_767_222_000)  // 31 December 2025, 11 pm.

  private func days(_ count: Int) -> [SleepDay] {
    (0..<count).map {
      let asleep = start.addingTimeInterval(Double($0) * 86_400)
      return SleepDay(asleep: asleep, wake: asleep.addingTimeInterval(8 * 3600), zone: "GMT")
    }
  }

  /// 6 pm on the evening of night `n`.
  private func evening(_ n: Int) -> Date { start.addingTimeInterval(Double(n) * 86_400 - 5 * 3600) }

  private func keeper() throws -> GuessKeeper {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return GuessKeeper(PartContext(kept: folder))
  }

  private var file: URL { folder.appending(path: "guesses.json") }

  private func book() throws -> GuessBook? {
    SavedStore(.guesses, in: folder, format: Format(new: GuessBook()))?.read().value
  }

  @Test func aSecondLookDoesNothingAndForgettingTakesTheFile() async throws {
    let keeper = try keeper()
    #expect(keeper.look(days(5), at: evening(5), calendar: calendar))
    let written = try Data(contentsOf: file)
    #expect(!keeper.look(days(5), at: evening(5).addingTimeInterval(600), calendar: calendar))
    #expect(keeper.look(days(6), at: evening(6), calendar: calendar))
    #expect(try book()?.nights.map { $0.actual != nil } == [true, false])
    #expect(try Data(contentsOf: file) != written)

    _ = await keeper.carryOut(.plan(.forgetEverything), at: evening(6))
    #expect(!FileManager.default.fileExists(atPath: file.path))
  }

  @Test func aFileThatCantBeReadIsPutAside() throws {
    let keeper = try keeper()
    let broken = Data("not a file".utf8)
    try broken.write(to: file)
    keeper.look(days(5), at: evening(5), calendar: calendar)
    #expect(try Data(contentsOf: folder.appending(path: "guesses.aside-1.json")) == broken)
    #expect(try book()?.nights.count == 1)
  }
}
