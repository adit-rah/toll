import Foundation
import Promises
import Testing

@testable import LockRules

/// How many of a night's unlocks were asked for from one and the same locked app.
struct SameOneTests {
  /// 1:00 am, locked since 11:10 pm.
  private func night() throws -> Lived {
    let lived = try Lived.setUp()
    lived.send(.setRules(NightRules(unlocksAWeek: nil)))
    lived.use(to: try lived.date(7, 23, 10))
    try lived.pickUp(8, 1)
    return lived
  }

  private func tap(_ lived: Lived, _ mark: String?) {
    lived.phone.tapped = Tapped(mark: mark)
    lived.ask(nil, .tap)
    lived.phone.tapped = nil
  }

  private func unlock(_ lived: Lived, from mark: String?, after wait: TimeInterval = 20) {
    tap(lived, mark)
    lived.use(to: lived.now + wait)
    #expect(lived.send(.unlock(.fiveMinutes))?.refusal == nil)
    lived.use(to: lived.now + 60)
    #expect(!lived.isShut)
    lived.use(to: lived.now + 600)
    #expect(lived.isShut)
  }

  private func record(_ lived: Lived) throws -> NightRecord {
    lived.use(to: try lived.date(8, 7, 5))
    #expect(lived.book.note == nil, "no mark is left in the morning")
    return try #require(lived.book.nights.last)
  }

  @Test func theOneWithTheMost() throws {
    let lived = try night()
    for mark in ["a", "b", "a", "a"] { unlock(lived, from: mark) }
    let record = try record(lived)
    #expect(record.unlocks == 4 && record.sameOne == 3)
    let written = String(decoding: try JSONEncoder().encode(lived.book.nights), as: UTF8.self)
    #expect(!written.contains("\"a\"") && !written.contains("asked"))
  }

  @Test func nobodyCanSay() throws {
    let lived = try night()
    // The app was opened by itself, then a whole category was tapped, and then the tap was long ago.
    lived.send(.unlock(.fiveMinutes))
    lived.use(to: lived.now + 700)
    tap(lived, "a")
    unlock(lived, from: nil)
    unlock(lived, from: "a", after: 301)
    let record = try record(lived)
    #expect(record.unlocks == 3 && record.sameOne == nil)
  }

  @Test func oneTapIsForOneUnlock() throws {
    let lived = try night()
    tap(lived, "a")
    lived.send(.unlock(.fiveMinutes))
    lived.use(to: lived.now + 60)
    // Locked again at once, so it isn't counted, and the next wasn't asked for from anywhere.
    #expect(lived.send(.lockAgain)?.refusal == nil)
    lived.send(.unlock(.fiveMinutes))
    lived.use(to: lived.now + 700)
    let record = try record(lived)
    #expect(record.unlocks == 1 && record.sameOne == nil)
  }

  @Test func urgentIsNeverTiedToAnApp() throws {
    let lived = try night()
    tap(lived, "a")
    lived.send(.unlock(.urgent))
    lived.use(to: lived.now + 400)
    let record = try record(lived)
    #expect(record.urgent == 1 && record.sameOne == nil)
  }
}
