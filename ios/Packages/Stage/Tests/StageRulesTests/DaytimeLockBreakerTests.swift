import Foundation
import Promises
import StandIns
import Testing

@testable import StageRules

/// A daytime lock comes and goes while someone reads a page. It isn't the night, so the page stays.
@Suite struct DaytimeLockBreakerTests {
  private func studying(_ hour: Int) -> Snapshot {
    var now = moment(hour, state: nightState)
    now.lock = LockStatus(
      nightState, span: nil, apps: 3, unlocksLeft: 3, version: now.lock.version,
      daytime: [
        DaytimeOn(id: UUID(), name: "Study", until: now.now.addingTimeInterval(3 * 3600))
      ])
    return now
  }

  /// It was taken for the first look of the morning, at four in the afternoon: the page went and came
  /// again, from its top.
  @Test func itsEndIsNotTheMorning() {
    #expect(!MoveCause(from: studying(14), to: moment(16)).isTheLock)
  }

  @Test func itsBeginningIsNotTheNight() {
    #expect(!MoveCause(from: moment(14), to: studying(14)).isTheLock)
  }

  @Test func theNightsLockIsSeenAlsoAfterOne() {
    let night = moment(23, 30, state: nightState)
    #expect(MoveCause(from: moment(22), to: night).lockHappened)
    #expect(MoveCause(from: studying(20), to: night).lockHappened)
    #expect(MoveCause(from: night, to: moment(8)).firstLookThisMorning)
  }
}
