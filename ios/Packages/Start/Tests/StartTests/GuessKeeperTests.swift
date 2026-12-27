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

  @Test func forgettingLastNightInTheEveningTakesLastNight() async throws {
    let keeper = try keeper()
    for n in 5...7 { keeper.look(days(n), at: evening(n), calendar: calendar) }
    #expect(try book()?.nights.map { $0.actual != nil } == [true, true, false])
    let first = try #require(try book()?.nights.first)
    let forget = AppCommand.plan(.forget(fact: FactKey.lastNightMinutes.id))
    _ = await keeper.carryOut(forget, at: evening(7))
    #expect(try book()?.nights == [first])
  }

  @Test func forgettingLastNightInTheMorningKeepsTheOneBefore() async throws {
    let keeper = try keeper()
    for n in 5...6 { keeper.look(days(n), at: evening(n), calendar: calendar) }
    let morning = evening(7).addingTimeInterval(-9 * 3600)
    keeper.look(days(7), at: morning, calendar: calendar)
    _ = await keeper.carryOut(.plan(.forget(fact: FactKey.lastNightMinutes.id)), at: morning)
    #expect(try book()?.nights.map { $0.actual != nil } == [true])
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
