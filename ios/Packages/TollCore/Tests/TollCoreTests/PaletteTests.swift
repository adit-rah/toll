import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D166: the Night palette holds through the night's lock hours, its buffers included (the same
/// hours `Selling` uses for the night), through a pause, across a change of clock, and while Dawn
/// rises and shows its morning, until the buffer after waking ends.
struct PaletteTests {
  /// 10:30 pm to 7 am, locking 30 minutes before bed and 15 after waking: 10 pm to 7:15 am.
  func state() -> DuskState {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 16, 9)
    s.trial.start = date(2026, 11, 16, 9)
    s.screenTimeAllowed = true
    s.gap.minutes = 30
    s.after.minutes = 15
    return s
  }

  func palette(_ s: DuskState, _ now: Date, _ calendar: Calendar = london) -> Palette {
    Palette.at(s, now: now, calendar: calendar)
  }

  @Test func theLockHoursAreNightToTheMinute() {
    let s = state()
    #expect(palette(s, date(2026, 11, 17, 21, 59, 59)) == .day)
    #expect(palette(s, date(2026, 11, 17, 22)) == .night)
    #expect(palette(s, date(2026, 11, 17, 23, 40)) == .night)
    #expect(palette(s, date(2026, 11, 18, 7, 14, 59)) == .night)
    #expect(palette(s, date(2026, 11, 18, 7, 15)) == .day)
    #expect(palette(s, date(2026, 11, 18, 12)) == .day)
  }

  /// The night's hours `Selling` uses: with only the night set up and nothing locked, the price and
  /// Night never show together, and one of the two always does.
  @Test func itFollowsTheSameHoursAsThePrice() {
    let s = state()
    var minute = date(2026, 11, 17, 21)
    while minute < date(2026, 11, 18, 8) {
      let sells = Selling.allowed(s, now: minute, calendar: london)
      #expect((palette(s, minute) == .night) == !sells)
      minute.addTimeInterval(5 * 60)
    }
  }

  /// Off, or past the free nights with nothing bought: nothing locks, but the room is still dark.
  @Test func nightHoldsWithNothingLocked() {
    var s = state()
    s.offs = [DuskOff(since: date(2026, 11, 17, 20), until: nil)]
    #expect(palette(s, date(2026, 11, 17, 23, 40)) == .night)
    var lapsed = state()
    lapsed.trial.start = date(2026, 11, 1, 12)
    run(&lapsed, date(2026, 11, 17, 23))
    #expect(!lapsed.isBlocking)
    #expect(palette(lapsed, date(2026, 11, 17, 23)) == .night)
  }

  /// Another block on in the day is not the night; no night set up is never the night.
  @Test func onlyTheNightMakesNight() {
    var s = state()
    s.blocks.append(studyBlock())
    #expect(palette(s, date(2026, 11, 17, 11)) == .day)
    var none = DuskState()
    none.blocks = []
    #expect(palette(none, date(2026, 11, 17, 23, 40)) == .day)
  }

  /// A lock held from London's hours in Tokyo's daytime (D148) is still the night.
  @Test func aLockHeldFromAnotherZoneIsNight() {
    var s = state()
    s.trial.purchased = true
    run(&s, date(2026, 11, 17, 23), .windowStart)
    #expect(s.isBlocking)
    let tokyo = calendar("Asia/Tokyo")
    #expect(palette(s, date(2026, 11, 17, 23, 1), tokyo) == .night)
    run(&s, date(2026, 11, 18, 7, 16), .windowEnd)
    #expect(palette(s, date(2026, 11, 18, 7, 16), tokyo) == .day)
  }

  /// A pause lifts the shield, not the night: the room is as dark with the apps open.
  @Test func aPausedNightIsStillNight() {
    var s = state()
    s.trial.purchased = true
    let chosen = date(2026, 11, 17, 23)
    run(&s, chosen, .windowStart)
    #expect(apply(.startDoor(), &s, chosen) == nil)
    run(&s, chosen, .doorChosen)
    let opens = chosen.addingTimeInterval(60)
    let opened = run(&s, opens, .doorStart)
    #expect(s.door?.phase == .open)
    #expect(opened.shield.isOff)
    #expect(palette(s, opens) == .night)
    #expect(palette(s, opens.addingTimeInterval(5 * 60)) == .night)
  }

  /// The nights London's clocks change (25 Oct 2026 back, 28 Mar 2027 forward): 10 pm to 7:15 am
  /// by the wall clock, to the minute, whatever the night's length.
  @Test func theClockChangeNightsKeepTheirWallClockEdges() {
    let s = state()
    for (day, month, year) in [(24, 10, 2026), (27, 3, 2027)] {
      #expect(palette(s, date(year, month, day, 21, 59)) == .day)
      #expect(palette(s, date(year, month, day, 22)) == .night)
      #expect(palette(s, date(year, month, day + 1, 1, 30)) == .night)
      #expect(palette(s, date(year, month, day + 1, 3, 30)) == .night)
      #expect(palette(s, date(year, month, day + 1, 7, 14)) == .night)
      #expect(palette(s, date(year, month, day + 1, 7, 15)) == .day)
    }
  }

  /// Dawn's rise ends at wake; its morning stays up until Done. Both are inside the night's lock
  /// until the buffer after waking ends, so the screens under Dawn are Night until 7:15.
  @Test func dawnSitsInsideTheNight() {
    let s = state()
    #expect(palette(s, date(2026, 11, 18, 6, 40)) == .night)
    #expect(palette(s, date(2026, 11, 18, 7, 5)) == .night)
    #expect(palette(s, date(2026, 11, 18, 7, 15)) == .day)
  }

  /// Tonight's sky is true black with its stars only inside the night, and only when chosen.
  @Test func theBlackSkyIsNightOnlyAndChosen() {
    let s = state()
    var black = TollConfig.defaults
    black.sky.tonightBlackAtNight = true
    func sky(_ now: Date, _ config: TollConfig) -> TonightSky {
      TonightSky(
        state: s, log: [], history: [], now: now, calendar: london, off: false, config: config)
    }
    #expect(!sky(date(2026, 11, 17, 23, 40), .defaults).black)
    #expect(sky(date(2026, 11, 17, 23, 40), black).black)
    #expect(!sky(date(2026, 11, 17, 21, 59), black).black)
    #expect(!sky(date(2026, 11, 18, 7, 15), black).black)
  }
}
