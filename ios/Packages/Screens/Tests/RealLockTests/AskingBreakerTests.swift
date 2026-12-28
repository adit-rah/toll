import Foundation
import Promises
import StandIns
import Testing
import Words

@testable import HomePages
@testable import LockRules

/// The pages ask the lock first. Does a tap then do what the page said?
@Suite struct AskingBreakerTests {
  private let study = UUID()

  private func daytime(_ from: TimeOfDay, _ to: TimeOfDay) -> LockCommand {
    .saveDaytime(DaytimeLock(id: study, name: "Study", weekdays: Set(1...7), from: from, to: to))
  }

  /// Tonight was planned for 12:50, and the usual lock is 11:10: two hours later is 1:10.
  @Test(arguments: [TimeOfDay(1, 10), .init(1, 15), .init(2)])
  func aTimeThatCanBeSavedIsTaken(time: TimeOfDay) throws {
    let lived = try Lived.setUp()
    lived.send(.tonight(Span(lock: try lived.date(8, 0, 50), unlock: try lived.date(8, 6, 30))))
    var state = TonightSheets.State()
    _ = TonightSheets.tap(.time("time", time), on: .lockLaterTime, &state, lived.shown)
    let page = TonightSheets.page(.lockLaterTime, state, lived.shown)
    guard page.main?.enabled == true else { return }
    let steps = TonightSheets.tap(.tap("save"), on: .lockLaterTime, &state, lived.shown)
    #expect(!steps.isEmpty, "Save does nothing: \(page.all)")
  }

  /// The plan's lock ended at 6:30, and they locked again by hand until the usual 7:00.
  @Test func imUpAfterLockingAgainInTheMorning() throws {
    let lived = try Lived.setUp()
    lived.send(.tonight(Span(lock: try lived.date(7, 23, 30), unlock: try lived.date(8, 6, 30))))
    lived.use(to: try lived.date(8, 6, 31))
    #expect(!lived.isShut)
    lived.send(.lockNow(from: .app))
    lived.use(to: lived.now + 60)
    let said = lived.home.all
    guard lived.isShut, said.contains("I’m up") else { return }
    let refusal = lived.tap(.choose("night", "im-up"))
    #expect(!lived.isShut, "\(said) -> \(refusal as Any) \(lived.status.state)")
  }

  @Test func imUpUntilTonightThoughStudyComesFirst() throws {
    let lived = try Lived.setUp()
    lived.send(daytime(.init(9), .init(10)))
    lived.use(to: try lived.date(8, 6, 40))
    let said = lived.home.all
    lived.tap(.choose("night", "im-up"))
    lived.use(to: try lived.date(8, 9, 5))
    #expect(!(said.contains("Unlocks until tonight") && lived.isShut), "\(said)")
  }

  /// Skipped, with half the day or more still to come.
  @Test(arguments: [(TimeOfDay(7, 5), false), (.init(14), true), (.init(14), false)])
  func aSkipCanBeTakenBackAllDay(at: TimeOfDay, study: Bool) throws {
    let lived = try Lived.setUp()
    if study { lived.send(daytime(.init(15), .init(16))) }
    lived.use(to: try lived.date(8, at.hour, at.minute))
    lived.send(.skipTonight)
    let said = lived.home.all
    #expect(!said.contains("nearly time to unlock"), "\(said)")
    #expect(said.contains("Lock at 11:10"), "\(said)")
  }

  /// Nothing is on, and it's hours until the next lock.
  @Test(arguments: 0..<24) func nothingIsNearlyOver(hour: Int) throws {
    let lived = try Lived.setUp()
    lived.send(daytime(.init(15), .init(16)))
    lived.use(to: try lived.date(8, hour, 5))
    for command in [LockCommand.skipTonight, .pause(.chosen, until: nil), .unlock(.urgent)] {
      let other = Lived(copying: lived)
      other.send(command)
      for page in [other.home, other.sheet(.lockNow), other.sheet(.lockLater)]
      where page.all.contains("nearly time to unlock") {
        let nears = try [other.date(8, 7), other.date(8, 16), other.date(9, 7)].contains {
          (0...900).contains($0.timeIntervalSince(other.now))
        }
        #expect(nears, "\(command) \(page.all)")
      }
    }
  }
}

/// Skipped in the evening: the next lock is tomorrow's, and one tap brings tonight's back.
@Test func homeAfterSkippingTonightSaysTomorrowAndTakesItBack() throws {
  let lived = try Lived.setUp()
  lived.use(to: try lived.date(8, 20, 0))
  lived.send(.skipTonight)
  let page = lived.home
  let said = page.all.replacingOccurrences(of: "\u{a0}", with: " ")
  #expect(said.contains("Next lock, tomorrow"), "\(said)")
  #expect(said.contains("Your apps stay unlocked tonight."), "\(said)")
  #expect(
    page.main?.label.text.replacingOccurrences(of: "\u{a0}", with: " ")
      == "Lock at 11:10 pm after all", "\(said)")
  lived.tap(.tap("after-all"))
  #expect(lived.status.state != .skipped)
}
