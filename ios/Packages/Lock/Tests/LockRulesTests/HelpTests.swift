import Foundation
import Promises
import StandIns
import Testing

@testable import LockRules

/// Someone reaches for help from another person. Apps are open for an hour, and afterwards nothing says
/// so.
struct HelpTests {
  enum From: CaseIterable { case locked, waiting, fiveMinutes, urgent, beforeTheLock, lastMinutes }

  private func start(_ from: From) throws -> Lived {
    let lived = try Lived.setUp()
    switch from {
    case .beforeTheLock: lived.use(to: try lived.date(7, 22, 40))
    // The night ends at 7, and a daytime lock begins 20 minutes later. On one weekday: files are
    // compared to the letter, and several are written in any order.
    case .lastMinutes:
      lived.send(
        .saveDaytime(
          DaytimeLock(
            id: UUID(), name: "", weekdays: [3], from: .init(7, 20), to: .init(12))))
      lived.use(to: try lived.date(8, 6, 50))
    default: lived.use(to: try lived.date(8, 2))
    }
    if from == .waiting || from == .fiveMinutes { lived.send(.unlock(.fiveMinutes)) }
    if from == .fiveMinutes { lived.use(to: lived.now + 120) }
    if from == .urgent { lived.send(.unlock(.urgent)) }
    return lived
  }

  /// Asked for with 5 minutes to go, "It's urgent" has its own whole 5 minutes, so that's left out.
  @Test(arguments: From.allCases) func appsAreOpenForAnHour(from: From) throws {
    let lived = try start(from)
    #expect(lived.send(.unlockForHelp)?.refusal == nil)
    let end = lived.now + 3600
    while lived.now < end {
      #expect(!lived.isShut && lived.broken() == nil)
      #expect(lived.status.state == .unlocked(.urgent, locksAgain: end))
      if end.timeIntervalSince(lived.now) > 300 {
        for shorter in [LockCommand.unlock(.urgent), .unlock(.fiveMinutes), .keepLocked] {
          lived.send(shorter)
        }
      }
      lived.use(to: lived.now + 60)
    }
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// Once more is an hour from then.
  @Test func askedAgainItStartsAgain() throws {
    let lived = try start(.locked)
    lived.send(.unlockForHelp)
    lived.use(to: lived.now + 1800)
    lived.send(.unlockForHelp)
    #expect(lived.status.state == .unlocked(.urgent, locksAgain: lived.now + 3600))
  }

  @Test(arguments: From.allCases) func lockAgainEndsIt(from: From) throws {
    let lived = try start(from)
    lived.send(.unlockForHelp)
    if from == .lastMinutes { lived.use(to: try lived.date(8, 7, 10)) }
    #expect(lived.send(.lockAgain)?.refusal == nil)
    #expect(lived.isShut == ![.beforeTheLock, .lastMinutes].contains(from))
    // The next lock no longer waits.
    lived.use(to: lived.now + 2400)
    #expect(lived.isShut && lived.broken() == nil)
  }

  /// With nothing locked for the next hour there's nothing to say, and "Lock now" locks.
  @Test func withNothingToOpenNothingChanges() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(7, 20))
    // Beside one whose lock was only looked at.
    let other = Lived(copying: lived)
    other.send(.keepLocked)
    #expect(lived.send(.unlockForHelp)?.refusal == nil)
    #expect(lived.status.state == .open && lived.book == other.book)
    lived.send(.lockNow(from: .app))
    #expect(lived.isShut)
  }

  enum Trouble: CaseIterable { case none, refused, forgotten, restart, clockMoved, movedAndRefused }

  /// Two phones that differ in this alone hold the same files afterwards, to the letter.
  @Test(arguments: From.allCases, Trouble.allCases)
  func afterwardsNothingSaysSo(from: From, trouble: Trouble) throws {
    let start = try start(from)
    start.phone.ticks = Ticks(boot: "1", seconds: 0)
    start.ask(nil)
    let phones = [Lived(copying: start), Lived(copying: start)]
    for (lived, asks) in zip(phones, [true, false]) {
      lived.ids = Dice(seed: 1)
      if [.refused, .movedAndRefused].contains(trouble) {
        lived.phone.refuses = { $0.name.hasPrefix("relock") }
      }
      // Someone waiting for 5 minutes gets help instead of them.
      lived.send(asks ? .unlockForHelp : .keepLocked)
      if !asks, from == .fiveMinutes || from == .urgent { lived.send(.lockAgain) }
      if trouble == .forgotten {
        lived.phone.timers = lived.phone.timers.filter { !$0.key.hasPrefix("relock") }
      }
      for minute in 1...100 {
        lived.now += 60
        lived.phone.ticks?.seconds += 60
        if minute == 30, trouble == .restart { lived.phone.ticks = Ticks(boot: "2", seconds: 5) }
        if minute == 30, [.clockMoved, .movedAndRefused].contains(trouble) { lived.now += 600 }
        lived.hear()
        if minute % 10 == 0 { lived.ask(nil) }
      }
    }
    let (asked, not) = (phones[0], phones[1])
    #expect(asked.isShut && not.isShut)
    let (a, b) = (try written(asked, from), try written(not, from))
    #expect(a == b)
    #expect(Set(asked.phone.timers.keys) == Set(not.phone.timers.keys))
    if from == .fiveMinutes {
      #expect(asked.status.state == not.status.state)
    } else {
      #expect(asked.status == not.status)
    }
  }

  private func written(_ lived: Lived, _ from: From) throws -> [String] {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
    var book = lived.book
    // The first 5 minutes were asked for before, and they count: in one of them "Lock again" gave them
    // back.
    if from == .fiveMinutes {
      book.counted = []
      book.note?.unlocks = 0
    }
    return String(decoding: try encoder.encode(book), as: UTF8.self).components(separatedBy: "\n")
      + ["\(String(describing: lived.phone.spare))"]
      // It says how many are left, and there's one less, as above.
      + (from == .fiveMinutes ? [] : ["\(String(describing: lived.phone.answer))"])
  }
}
