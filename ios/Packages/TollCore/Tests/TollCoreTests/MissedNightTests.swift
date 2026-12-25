import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D130: last night was due and didn't lock, and nothing the person did says why. Tonight says so,
/// as a problem, until the next night starts; a night away, with Screen Time off or after the free
/// nights still says nothing new (D69).
struct MissedNightTests {
  let sleep = BlockID("sleep")

  func line(
    _ at: Date, _ cause: ReconcileCause, active: [BlockID] = [], home: Bool? = true,
    inWindow: Bool = true, screenTime: Bool? = true
  ) -> Transition {
    Transition(
      at: at, cause: cause, blockOn: !active.isEmpty, changed: false, home: home,
      inWindow: inWindow, entitled: true, active: active, screenTime: screenTime)
  }

  /// The Sleep block at home, set up a week before; home in the evening of the 16th.
  func state(anywhere: Bool = false) -> DuskState {
    var s = setUp()
    if anywhere { s.blocks = [sleepBlock(place: nil)] }
    s.setupFinishedAt = date(2026, 11, 10, 12)
    return s
  }

  let evening = date(2026, 11, 16, 18)
  /// Setup's own line: the log reaches back to before the night.
  var reach: [Transition] { [line(date(2026, 11, 12, 15), .edit, home: nil, inWindow: false)] }

  func home(_ now: Date, _ log: [Transition], state: DuskState) -> HomeSnapshot {
    HomeSnapshot(state: state, log: log, now: now, calendar: london)
  }

  @Test func aNightThatNeverStartedSaysSo() {
    // Home at 6 pm; no wake all night, as when iOS dropped the schedules.
    let log = [line(evening, .arrived, inWindow: false)]
    let morning = home(date(2026, 11, 17, 9), log, state: state())
    #expect(morning.band.card == .missedNight)
    #expect(morning.lastNight == nil)
    #expect(!morning.band.hasLastNight)
    #expect(Copy.Home.missedNightCard == "Last night didn't lock, and Dusk has set it up again.")
  }

  /// The night's wakes came but didn't turn it on, as when they couldn't read the state.
  @Test func wakesThatDidntLockSaySo() {
    let log = [
      line(evening, .arrived, inWindow: false),
      line(date(2026, 11, 16, 22, 30), .windowStart),
      line(date(2026, 11, 17, 7), .windowEnd, inWindow: false),
    ]
    #expect(home(date(2026, 11, 17, 9), log, state: state()).band.card == .missedNight)
  }

  /// Anywhere, any line from before the night will do; with none, the log doesn't reach back to
  /// the night and nothing is claimed.
  @Test func anywhereNeedsOnlyTheLogToReachBack() {
    let s = state(anywhere: true)
    #expect(home(date(2026, 11, 17, 9), reach, state: s).band.card == .missedNight)
    #expect(home(date(2026, 11, 17, 9), [], state: s).band.card != .missedNight)
  }

  @Test func untilTheNextNightStarts() {
    let s = state(anywhere: true)
    let log = reach
    #expect(home(date(2026, 11, 17, 15), log, state: s).band.card == .missedNight)
    // The hour before the lock belongs to the night, but a problem still shows.
    #expect(home(date(2026, 11, 17, 22), log, state: s).band.card == .missedNight)
    #expect(home(date(2026, 11, 17, 22, 31), log, state: s).band.card != .missedNight)
    #expect(home(date(2026, 11, 17, 6), log, state: s).band.card != .missedNight)
  }

  @Test func aNightThatRanSaysNothingNew() {
    let log = [
      line(date(2026, 11, 16, 22, 30), .windowStart, active: [sleep]),
      line(date(2026, 11, 17, 7), .windowEnd),
    ]
    let morning = home(date(2026, 11, 17, 9), log, state: state())
    #expect(morning.band.card != .missedNight)
    #expect(morning.lastNight?.outcome == .ran)
  }

  @Test func awayFromHomeSaysNothingNew() {
    let left = [line(evening, .left, home: false, inWindow: false)]
    #expect(home(date(2026, 11, 17, 9), left, state: state()).band.card != .missedNight)
    let awayAtStart = [line(date(2026, 11, 16, 22, 30), .windowStart, home: false)]
    #expect(home(date(2026, 11, 17, 9), awayAtStart, state: state()).band.card != .missedNight)
    // Where the phone was isn't known: nothing is claimed.
    #expect(home(date(2026, 11, 17, 9), [], state: state()).band.card != .missedNight)
  }

  @Test func screenTimeOffSaysItsOwnThing() {
    let log = [line(date(2026, 11, 16, 22, 30), .windowStart, active: [sleep], screenTime: false)]
    let morning = home(date(2026, 11, 17, 9), log, state: state())
    #expect(morning.band.card != .missedNight)
    #expect(morning.lastNight?.outcome == .noScreenTime)
  }

  @Test func afterTheFreeNightsNothing() {
    var s = state(anywhere: true)
    s.trial.entitled = false
    #expect(home(date(2026, 11, 17, 9), reach, state: s).band.card != .missedNight)
  }

  /// The review's case: the free nights end on the morning of the 16th, the night of the 16th is
  /// Off and logs nothing, and the purchase comes at 8 am on the 17th. That night was Off, not
  /// missed (D130).
  @Test func aNightOffBeforeThePurchaseNothing() {
    let log = [
      line(date(2026, 11, 16, 7), .windowEnd, inWindow: false),
      Transition(
        at: date(2026, 11, 16, 9), cause: .launch, blockOn: false, changed: true, home: true,
        inWindow: false, entitled: false, active: [], screenTime: true),
      Transition(
        at: date(2026, 11, 17, 8), cause: .entitlement, blockOn: false, changed: true, home: true,
        inWindow: false, entitled: true, active: [], screenTime: true),
    ]
    #expect(home(date(2026, 11, 17, 9), log, state: state()).band.card != .missedNight)
  }

  /// Screen Time access removed before the night, given back before Dusk was opened: the app's
  /// line from before the night says it was off.
  @Test func screenTimeOffGoingInNothing() {
    let log = [
      line(evening, .arrived, inWindow: false),
      line(date(2026, 11, 16, 20), .permission, inWindow: false, screenTime: false),
    ]
    #expect(home(date(2026, 11, 17, 9), log, state: state()).band.card != .missedNight)
  }

  @Test func aSleepBlockSwitchedOffNothing() {
    var s = state(anywhere: true)
    s.blocks[0].isOn = false
    #expect(home(date(2026, 11, 17, 9), reach, state: s).band.card != .missedNight)
  }

  /// The first night begins after setup; one already under way at setup isn't Dusk's to claim.
  @Test func aNightBeforeSetupNothing() {
    var s = state(anywhere: true)
    s.setupFinishedAt = date(2026, 11, 16, 23)
    #expect(home(date(2026, 11, 17, 9), reach, state: s).band.card != .missedNight)
  }

  /// Screen Time off now is the problem that shows first: the state says it, and no card follows
  /// it (#284).
  @Test func screenTimeOffNowComesFirst() {
    let morning = HomeSnapshot(
      state: state(anywhere: true), log: reach, now: date(2026, 11, 17, 9), calendar: london,
      screenTime: false)
    #expect(morning.hero == .screenTimeOff)
    #expect(morning.band.card == nil)
  }
}
