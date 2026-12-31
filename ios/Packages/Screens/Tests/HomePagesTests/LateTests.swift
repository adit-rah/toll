import Foundation
import Promises
import StandIns
import Testing

@testable import HomePages

/// The morning after something went wrong, home says so without being asked.
@Suite struct LateTests {
  static func after(
    _ start: NightRecord.Start, _ end: NightRecord.End = .onTime, at now: Snapshot
  ) -> Snapshot {
    var now = now
    let record = NightRecord(
      night: now.night, planned: Span(lock: moment(23, 10), unlock: moment(7)), start: start,
      end: end, version: 0)
    now.nights = [record]
    return now
  }

  @Test func aLateLockIsThePicture() {
    let page = home(Self.after(.late(minutes: 14), at: at(7, 30)))
    #expect(page.said == "Last night, apps locked at 11:24 pm")
    #expect(page.headline?.below == "That’s 14 minutes late.")
    #expect(page.texts.first == "What we know")
    #expect(
      page.texts.last == "Your phone was in use at 11:10 pm, and the lock didn’t start.")
    #expect(page.rows.map(\.name.text) == ["Tell us about it"] && page.buttons == [])
  }

  @Test func aLockThatNeverCameIsSaidToo() {
    let page = home(Self.after(.never, at: at(7, 30)))
    #expect(page.said == "Last night No lock")
    #expect(page.headline?.below == "Apps were due to lock at 11:10 pm.")
  }

  @Test func aLateUnlockIsSaidAfterwards() {
    let page = home(Self.after(.onTime, .late(minutes: 24), at: at(8, 0)))
    #expect(page.said == "Your apps are unlocked 7:24 am")
    #expect(page.headline?.below == "They should have unlocked at 7:00 am.")
  }

  @Test func byTheEveningItsOldNews() {
    var later = Self.after(.late(minutes: 14), at: at(7, 30))
    later.now = moment(7).addingTimeInterval(5.5 * 3600)
    let page = home(later)
    #expect(page.said == "Apps lock at 11:10 pm")
  }

  /// A phone left alone isn't late.
  @Test func lockedAtFirstUseIsNoFault() {
    let page = home(Self.after(.firstUse, at: at(7, 30)))
    #expect(page.said?.hasPrefix("Last night") == false)
  }
}
