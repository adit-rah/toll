import Foundation
import Testing

@testable import SavedFiles

/// What someone said without having seen the file, on top of what's in it.
@Suite struct AddedTests {
  private enum Choice: Codable, Sendable, Equatable {
    case at(Int)
    case after(Int, Bool)
  }
  private struct Kept: Codable, Sendable, Equatable {
    var choice: Choice?
    var usual = Choice.at(1)
    var days: [Int: Date] = [:]
    var byChoice: [String: Choice] = [:]
    var big: Int64 = 0
    var part = 0.0
  }

  private func added<V: Codable & Sendable>(_ now: V, _ was: V? = nil, to there: V) throws -> V {
    let store = try #require(SavedStore<V>(.setup, in: URL(filePath: "/kept")))
    return store.adding(now, since: was, to: there)
  }
  private let date = Date(timeIntervalSinceReferenceDate: 800_000_000.123_456)

  @Test func whatNobodyChangedStaysToTheLastDigit() throws {
    var there = Kept()
    there.choice = .after(3, true)
    there.usual = .at(5)
    there.days = [1: date]
    there.byChoice = ["a": .at(2)]
    there.big = 9_007_199_254_740_993
    there.part = 0.1 + 0.2
    #expect(try added(Kept(), Kept(), to: there) == there)

    var now = Kept()
    now.days = [2: date]
    now.byChoice = ["a": .after(1, false), "b": .at(3)]
    var all = there
    all.days = [1: date, 2: date]
    all.byChoice = now.byChoice
    #expect(try added(now, Kept(), to: there) == all)
  }

  /// A choice of another kind is never mixed with the one that was there.
  @Test func anotherChoiceTakesTheWholePlace() throws {
    var (there, now) = (Kept(), Kept())
    there.choice = .at(2)
    there.usual = .at(4)
    now.choice = .after(3, true)
    now.usual = .after(1, true)
    let all = try added(now, to: there)
    #expect(all.choice == now.choice && all.usual == now.usual)
  }

  @Test func oneAnswerOrAListWithNothingAroundIt() throws {
    #expect(try added(true, to: false))
    #expect(try added("new", to: "old") == "new")
    #expect(try added(["b"], to: ["a"]) == ["a", "b"])
    // Seen before, and taken away since.
    #expect(try added(["c"], ["b"], to: ["a", "b"]) == ["a", "c"])
  }
}
