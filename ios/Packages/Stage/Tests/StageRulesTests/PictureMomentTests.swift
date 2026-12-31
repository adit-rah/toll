import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import StageRules

/// The light has one moment, begun by the lock and by nothing else.
@Suite struct PictureMomentTests {
  private let tap = ContinuousClock.now
  private let question = Page(PageID("lock-now"), .view, skyLight: .standing(0.8))
  private let tonight = page(.home, id: "tonight")

  private func span(_ now: Snapshot) throws -> Span { try #require(now.lock.span) }

  private func at(_ now: Snapshot, _ date: Date) -> Snapshot {
    var now = now
    now.now = date
    return now
  }

  private func later(_ seconds: Double) -> ContinuousClock.Instant {
    tap.advanced(by: .seconds(seconds))
  }

  private func next(
    after playing: PictureMoment? = nil, _ was: Snapshot, _ now: Snapshot, on page: Page? = nil,
    seconds: Double = 0
  ) -> PictureMoment? {
    var next = PictureMoment.next(
      after: playing, was, now, on: page ?? question, at: later(seconds))
    if next != playing { #expect(next?.hasBegun != true && next?.ends == nil) }
    next?.begin(at: later(seconds + StageNumbers.lightWaits))
    return next
  }

  /// 8:00 pm, and the same evening just locked by hand.
  private func evening() throws -> (open: Snapshot, locked: Snapshot) {
    let open = moment(20)
    var locked = open
    let until = open.now + 10
    locked.lock = LockStatus(
      .locked(Locked(since: open.now, early: true, undoUntil: until)),
      span: Span(lock: open.now, unlock: try span(open).unlock), apps: 3, unlocksLeft: nil,
      version: 1)
    return (open, locked)
  }

  @Test func appsLockingIsSeenOnlyAsItHappens() throws {
    let locked = moment(23, 30, state: nightState)
    let lock = try span(locked).lock
    let before = at(moment(22), lock - 20)
    let played = next(before, at(locked, lock + 1))
    #expect(played?.turns.map(\.kind) == [.set])
    #expect(played?.evening.now == lock - 20)
    // Coming back half an hour later, or looking again once it's locked.
    #expect(next(before, at(locked, lock + 1800)) == nil)
    #expect(next(at(locked, lock + 1), at(locked, lock + 2)) == nil)
  }

  /// An evening went to night in one frame: a second before a lock by hand its own sky is all but dark.
  @Test func lockedEarlyByHandItStartsFromTheEveningOnShow() throws {
    let (open, locked) = try evening()
    let played = try #require(next(open, locked))
    #expect(played.evening.now == open.now - 1 && played.evening.span == open.lock.span)
    #expect(played.night.span == locked.lock.span)
    #expect(played.stood == .standing(0.8))
  }

  /// Each page that came began it anew, so the light was back at its full height on Tonight.
  @Test func noPageThatComesBeginsItAgain() throws {
    let (open, locked) = try evening()
    let played = try #require(next(open, locked))
    for page in [tonight, page(.list, id: "sleep"), question] {
      #expect(next(after: played, locked, at(locked, locked.now + 2), on: page, seconds: 2) == nil)
    }
  }

  @Test func undoGoesOnFromTheSameMoment() throws {
    let (open, locked) = try evening()
    let played = try #require(next(open, locked))
    let undone = try #require(next(after: played, locked, open, on: tonight, seconds: 3))
    #expect(undone.turns.map(\.kind) == [.set, .rise] && undone.turns.first == played.turns.first)
    #expect(undone.evening == played.evening && undone.night == played.night)
    // And a new lock from there.
    let again = try #require(next(after: undone, open, locked, seconds: 4))
    #expect(again.turns.map(\.kind) == [.set, .rise, .set])
    #expect(try #require(again.ends) > later(10))
  }

  /// "Undo" is there for longer than the light goes down.
  @Test func undoneOnceItsOverTheLightComesUpFromTheNight() throws {
    let (open, locked) = try evening()
    let played = try #require(next(open, locked))
    let undone = try #require(next(after: played, locked, open, on: tonight, seconds: 8))
    #expect(undone.turns.map(\.kind) == [.rise])
    #expect(undone.night.span == locked.lock.span && undone.evening.span == open.lock.span)
    // An unlock that undoes nothing is no moment.
    #expect(next(locked, at(open, open.now + 11), on: tonight, seconds: 11) == nil)
  }

  @Test func daylightComesUpOnTheFirstLookInTheMorningAndNoOther() throws {
    let evening = moment(22)
    let night = try span(evening)
    let morning = at(moment(8), night.unlock + 3600)
    let played = next(evening, morning)
    #expect(played?.turns.map(\.kind) == [.rise])
    #expect(played?.night.now == night.unlock - 1)
    #expect(next(morning, at(morning, morning.now + 60)) == nil)
    #expect(next(evening, at(morning, night.unlock + 8 * 3600)) == nil)
  }
}
