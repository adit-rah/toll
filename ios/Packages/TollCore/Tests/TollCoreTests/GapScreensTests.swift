import Foundation
import SleepModel
import Testing

@testable import Lock
@testable import TollCore

/// D76 on screen: Tonight's lock and its gap, the strip's gap before the moon, Monday's card, the
/// offer to an install from before it, Settings › Before bed, the heads-up before the lock, and the
/// night record's gap and bed.
struct GapScreensTests {
  func plain(_ text: String?) -> String? { text?.replacingOccurrences(of: "\u{202F}", with: " ") }

  /// Set up on Monday the 16th at 3 pm, home set and at home, bought: a new install, gap 15.
  func installed() -> DuskState {
    var state = setUp()
    #expect(
      apply(
        .finishSetup(
          sleep: sleepBlock(), home: homePlace, trialStart: date(2026, 11, 16, 15), fit: d76),
        &state, date(2026, 11, 16, 15)) == nil)
    state.trial.purchased = true
    state.dismissedCards = [TonightCard.headsUp.rawValue]
    run(&state, date(2026, 11, 16, 15))
    return state
  }

  /// A week judged smooth: the gap grows from 15 to 30 at Monday noon.
  func grown() -> DuskState {
    var state = installed()
    for day in 16...20 {
      run(&state, date(2026, 11, day, 22, 20), .windowStart)
      run(&state, date(2026, 11, day + 1, 7, 1), .windowEnd)
    }
    run(&state, date(2026, 11, 23, 12))
    return state
  }

  // MARK: Tonight

  // MARK: Monday's card

  @Test func mondaysCardGoesOnceAnswered() {
    var kept = grown()
    #expect(apply(.keepGap, &kept, date(2026, 11, 23, 14)) == nil)
    var put = grown()
    #expect(apply(.dismissCard(.gapWeek), &put, date(2026, 11, 23, 14)) == nil)
    #expect(put.gap.minutes == 30)
    #expect(!put.dismissed(.gapWeek))
  }

  // MARK: Installs from before D76

  @Test func anInstallFromBeforeKeepsItsNightAndIsOfferedTheGapOnce() throws {
    var old = setUp()
    old.setupFinishedAt = date(2026, 11, 10, 15)
    old.trial.start = date(2026, 11, 10, 15)
    old.trial.purchased = true
    old.dismissedCards = [TonightCard.home.rawValue, TonightCard.headsUp.rawValue]
    let encoded = try DuskStore.encoder.encode(old)
    let object = try JSONSerialization.jsonObject(with: encoded)
    var json = try #require(object as? [String: Any])
    // A schema 2 file without a gap is from before D76 (`Migration.v2to3`).
    json["schema"] = 2
    json["gap"] = nil
    let state = DuskStore.decode(try JSONSerialization.data(withJSONObject: json))
    #expect(state.gap.minutes == 0)
    #expect(state.gap.offered)
    // The offer is a new install's start: 30 since #144.

    var yes = state
    #expect(apply(.gap(.grows(15)), &yes, date(2026, 11, 17, 15)) == nil)
    #expect(yes.gap.minutes == 15 && yes.gap.mode == .grows && !yes.gap.offered)
    // Nights before it was turned on had no gap.
    #expect(yes.gap.minutes(forNight: date(2026, 11, 16, 0)) == 0)
    #expect(yes.gap.minutes(forNight: date(2026, 11, 17, 0)) == 15)

    var no = state
    #expect(apply(.dismissCard(.gapOffer), &no, date(2026, 11, 17, 15)) == nil)
    #expect(no.gap.minutes == 0)
  }

  @Test func stepTwosFileIsAnInstallFromBefore() {
    #expect(Migration.fromV1(LegacyStateV1(settings: .init(window: usual))).gap == .existing)
  }

  // MARK: Settings › Before bed

  // MARK: The heads-up and Ready

  @Test func theHeadsUpComesTwentyMinutesBeforeTheLock() {
    var state = installed()
    var ups = HeadsUp.schedule(
      state, screenTime: true, permission: .allowed, now: date(2026, 11, 17, 15), calendar: london)
    #expect(ups.first?.at == date(2026, 11, 17, 21, 55))
    #expect(plain(ups.first?.body) == "10:15 pm – 7:00 am")
    // A change held through tonight moves every heads-up after it.
    run(&state, date(2026, 11, 17, 23))
    #expect(apply(.gap(.fixed(60)), &state, date(2026, 11, 17, 23)) == nil)
    ups = HeadsUp.schedule(
      state, screenTime: true, permission: .allowed, now: date(2026, 11, 17, 23), calendar: london)
    #expect(ups.first?.at == date(2026, 11, 18, 21, 10))
  }

  // MARK: The night record

  @Test func theRecordCarriesTheGapAndBed() throws {
    let state = grown()
    let log = [
      Transition(
        at: date(2026, 11, 23, 22), cause: .windowStart, blockOn: true, changed: true, home: true,
        inWindow: true, entitled: true, active: [BlockID("sleep")]),
      Transition(
        at: date(2026, 11, 24, 7), cause: .windowEnd, blockOn: false, changed: true, home: true,
        inWindow: false, entitled: true, active: []),
    ]
    let nights = NightFacts.ended(
      log: log, sleep: sleepBlock(), gap: state.gap, after: state.after,
      since: date(2026, 11, 16, 15),
      now: date(2026, 11, 24, 9), calendar: london)
    // Last week's nights had 15; Monday's had 30.
    #expect(nights.first?.gap == 15)
    let monday = try #require(nights.last)
    #expect(monday.gap == 30)
    #expect(monday.bed == date(2026, 11, 23, 22, 30))
    #expect(monday.plannedStart == date(2026, 11, 23, 22))
    let data = try #require(NightRecordLine.encode(monday, calendar: london, model: stamp))
    let record = try JSONDecoder().decode(NightRecord.self, from: data)
    #expect(record.plannedBedtime.hasPrefix("2026-11-23T22:30:00"))
    #expect(record.bed == record.plannedBedtime)
    #expect(record.gapMin == 30)
  }
}
