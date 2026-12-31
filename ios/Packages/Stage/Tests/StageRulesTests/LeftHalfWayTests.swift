import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import StageRules

/// The app left just as apps were locked, before the light had begun to go down, and opened again later.
@Suite struct LeftHalfWayTests {
  private let tap = ContinuousClock.now
  private let tonight = page(.home, id: "tonight")

  private func at(_ now: Snapshot, _ date: Date) -> Snapshot {
    var now = now
    now.now = date
    return now
  }

  /// Locked at 11:30 pm, and the light still waits for its page.
  private func left() throws -> (locked: Snapshot, playing: PictureMoment, span: Span) {
    let night = moment(23, 30, state: nightState)
    let span = try #require(night.lock.span)
    let locked = at(night, span.lock + 1)
    let playing = try #require(
      PictureMoment.next(after: nil, at(moment(22), span.lock - 20), locked, on: tonight, at: tap))
    #expect(!playing.hasBegun && playing.ends == nil)
    return (locked, playing, span)
  }

  @Test func theMorningIsTheMorningAndNotYesterdaysEvening() throws {
    let (locked, playing, span) = try left()
    let morning = at(moment(8), span.unlock + 3600)
    let next = try #require(
      PictureMoment.next(
        after: playing, locked, morning, on: tonight, at: tap.advanced(by: .seconds(36_000))))
    #expect(next.turns.map(\.kind) == [.rise])
    #expect(next.evening.now == morning.now)
  }

  @Test func laterInTheNightTheLightHasLongGoneDown() throws {
    let (locked, playing, _) = try left()
    let later = at(locked, locked.now + 3 * 3600)
    #expect(playing.still(from: locked, to: later, at: tap.advanced(by: .seconds(10_800))) == nil)
    // A page that took a moment to come still has it.
    let soon = at(locked, locked.now + 2)
    #expect(playing.still(from: locked, to: soon, at: tap.advanced(by: .seconds(2))) == playing)
  }
}
