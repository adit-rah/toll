import Alarm
import Foundation
import Promises
import StandIns
import Testing

@testable import MorningPages

/// An earlier alarm for one morning opens apps with it, and only that morning. The usual unlock here is
/// 7:00.
@MainActor struct EarlyUnlockTests {
  private func sent(_ choice: String, _ now: Snapshot) -> [LockCommand] {
    var state = Mornings.State()
    let page: PageID = choice == "same" || choice == "none-at-all" ? .alarmTime : .saturday
    let row = page == .saturday ? "saturday" : "wake"
    let picked = choice == "none-at-all" ? "none" : choice
    return Mornings.tap(.choose(row, picked), on: page, &state, now).compactMap {
      if case .send(.lock(let command)) = $0 { command } else { nil }
    }
  }

  private func span(_ unlock: TimeOfDay, _ now: Snapshot) throws -> Span {
    let span = try #require(now.lock.span)
    let end = try #require(friday.span(lock: .init(23, 10), unlock: unlock, in: now.calendar))
    return Span(lock: span.lock, unlock: end.unlock)
  }

  /// The alarm at 6:00 on weekdays, and the usual Saturday at 8:00.
  private func evening() -> Snapshot { at(18, on: friday, alarm: .init(6), weekend: .init(8)) }

  @Test func anEarlierAlarmForTomorrowUnlocksWithIt() throws {
    let now = evening()
    #expect(sent("today", now) == [.tonight(try span(.init(6), now))])
  }

  @Test func aLaterOneNeverUnlocksLater() {
    #expect(sent("usual", evening()) == [])
    #expect(sent("hour", evening()) == [])
  }

  /// Taken back, or made later, the morning gets its usual unlock again.
  @Test func takingItBackGivesTheUsualUnlockAgain() throws {
    var now = evening()
    let early = try span(.init(6), now)
    now.own[.alarm] = AlarmChoices(
      weekend: .init(8), once: .init(friday, .init(6), chosen: now.now))
    now.lock = LockStatus(
      now.lock.state, span: early, apps: now.lock.apps, unlocksLeft: now.lock.unlocksLeft,
      version: now.lock.version, tonight: .planned)
    for choice in ["none", "usual", "same", "none-at-all"] {
      #expect(sent(choice, now) == [.useUsualTonight], "\(choice)")
    }
  }

  @Test func aNightThatWasSkippedStaysSkipped() {
    var now = evening()
    now.lock = LockStatus(
      now.lock.state, span: now.lock.span, apps: now.lock.apps,
      unlocksLeft: now.lock.unlocksLeft, version: now.lock.version, tonight: .skipped)
    #expect(sent("today", now) == [])
  }
}
