import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D68, #104: one heads-up 20 minutes before each night that will block, asked for after the first
/// night, and nothing else.
struct HeadsUpTests {
  let sleepID = BlockID("sleep")

  /// Set up on Monday evening with home set, bought unless a test says otherwise, and the heads-up
  /// turned on unless a test says otherwise (D132).
  func state(
    purchased: Bool = true, finished: Date = date(2026, 11, 16, 21), chosen: Bool = true
  ) -> DuskState {
    var state = setUp()
    state.setupFinishedAt = finished
    state.trial.start = finished
    state.trial.purchased = purchased
    state.headsUp = chosen
    return state
  }

  func schedule(
    _ state: DuskState, _ now: Date, screenTime: Bool = true,
    permission: NotificationPermission = .allowed
  ) -> [HeadsUp] {
    HeadsUp.schedule(
      state, screenTime: screenTime, permission: permission, now: now, calendar: london)
  }

  func snapshot(_ state: DuskState, _ now: Date, notifications: NotificationPermission)
    -> HomeSnapshot
  {
    HomeSnapshot(state: state, log: [], now: now, calendar: london, notifications: notifications)
  }

  func plain(_ text: String?) -> String? { text?.replacingOccurrences(of: "\u{202F}", with: " ") }

  // MARK: When

  @Test func twentyMinutesBeforeEachOfTheWeeksNights() {
    let ups = schedule(state(), date(2026, 11, 17, 15))
    #expect(ups.count == 7)
    #expect(ups.first?.at == date(2026, 11, 17, 22, 10))
    #expect(ups.first?.start == date(2026, 11, 17, 22, 30))
    #expect(ups.first?.end == date(2026, 11, 18, 7))
    #expect(ups.last?.at == date(2026, 11, 23, 22, 10))
  }

  @Test func itSaysAppsLockAndTheNightsHours() {
    let first = schedule(state(), date(2026, 11, 17, 15)).first
    #expect(first?.title == "Apps lock in 20 min")
    #expect(plain(first?.body) == "10:30 pm – 7:00 am")
  }

  @Test func neverLate() {
    let ups = schedule(state(), date(2026, 11, 17, 22, 15))
    #expect(ups.first?.at == date(2026, 11, 18, 22, 10))
    #expect(ups.count == 6)
  }

  @Test func duringANightTheNextIsTomorrows() {
    var s = state()
    run(&s, date(2026, 11, 17, 23))
    #expect(s.isBlocking)
    #expect(schedule(s, date(2026, 11, 17, 23)).first?.at == date(2026, 11, 18, 22, 10))
  }

  @Test func eachNightOnItsOwnHours() {
    var s = state()
    s.blocks[0].schedule = WeeklySchedule(rules: [
      .init(days: Weekday.schoolNights, window: usual),
      .init(days: Weekday.weekendNights, window: TimeWindow(start: time(23, 30), end: time(9, 30))),
    ])
    let ups = schedule(s, date(2026, 11, 20, 12))
    // Friday and Saturday start later.
    #expect(
      ups.map(\.at).prefix(3) == [
        date(2026, 11, 20, 23, 10), date(2026, 11, 21, 23, 10), date(2026, 11, 22, 22, 10),
      ])
  }

  // MARK: Hours that change

  @Test func newHoursMoveIt() {
    var s = state()
    #expect(
      apply(
        .saveBlock(sleepBlock(TimeWindow(start: time(23), end: time(7)))), &s,
        date(2026, 11, 17, 15)) == nil)
    #expect(schedule(s, date(2026, 11, 17, 15)).first?.at == date(2026, 11, 17, 22, 40))
  }

  @Test func anEditHeldDuringTheNightMovesTheNightsAfterIt() {
    var s = state()
    run(&s, date(2026, 11, 17, 23))
    let later = sleepBlock(TimeWindow(start: time(23), end: time(7)))
    #expect(apply(.saveBlock(later), &s, date(2026, 11, 17, 23, 30)) == nil)
    #expect(s.pending[sleepID] != nil)
    let ups = schedule(s, date(2026, 11, 17, 23, 30))
    #expect(ups.first?.at == date(2026, 11, 18, 22, 40))
    // Once it applies, the same plan.
    run(&s, date(2026, 11, 18, 7, 5))
    #expect(s.pending.isEmpty)
    #expect(schedule(s, date(2026, 11, 18, 7, 5)) == ups)
  }

  // MARK: Only before a night that will block

  @Test func theFreeNightsOnly() {
    let ups = schedule(
      state(purchased: false, finished: date(2026, 11, 13, 21)), date(2026, 11, 17, 15))
    // Night 4 ended this morning; nights 5 to 7 are left.
    #expect(ups.count == 3)
    #expect(ups.last?.start == date(2026, 11, 19, 22, 30))
  }

  @Test func noneOnceTheFreeNightsHaveEnded() {
    var s = state(purchased: false, finished: date(2026, 11, 1, 21))
    run(&s, date(2026, 11, 17, 15))
    #expect(!s.trial.entitled)
    #expect(schedule(s, date(2026, 11, 17, 15)).isEmpty)
    s.trial.purchased = true
    #expect(schedule(s, date(2026, 11, 17, 15)).count == 7)
  }

  @Test func noneWithScreenTimeOff() {
    #expect(schedule(state(), date(2026, 11, 17, 15), screenTime: false).isEmpty)
  }

  @Test func noneWhenTheNightsBlockIsOff() {
    var s = state()
    s.blocks[0].isOn = false
    #expect(schedule(s, date(2026, 11, 17, 15)).isEmpty)
  }

  @Test func noneBeforeSetup() {
    var s = state()
    s.setupFinishedAt = nil
    #expect(schedule(s, date(2026, 11, 17, 15)).isEmpty)
  }

  // MARK: The switch and iOS

  @Test(arguments: [NotificationPermission.notAsked, .denied])
  func noneUntilIOSAllowsIt(permission: NotificationPermission) {
    #expect(schedule(state(), date(2026, 11, 17, 15), permission: permission).isEmpty)
  }

  @Test func theSwitchTurnsItOffAndOn() {
    var s = state()
    #expect(apply(.headsUp(false), &s, date(2026, 11, 17, 15)) == nil)
    #expect(schedule(s, date(2026, 11, 17, 15)).isEmpty)
    #expect(apply(.headsUp(true), &s, date(2026, 11, 17, 15)) == nil)
    #expect(schedule(s, date(2026, 11, 17, 15)).count == 7)
  }

  // MARK: Tonight's card

  /// Until the person answers it, whatever iOS has said: Dawn's reminder may have asked (D132).
  @Test func theCardComesTheMorningAfterTheFirstNightUntilItsAnswered() {
    let s = state(chosen: false)
    #expect(snapshot(s, date(2026, 11, 16, 21, 30), notifications: .notAsked).card == nil)
    let morning = snapshot(s, date(2026, 11, 17, 7, 30), notifications: .notAsked)
    #expect(morning.card == .headsUp)
    #expect(morning.headsUp?.at == date(2026, 11, 17, 22, 10))
    #expect(snapshot(s, date(2026, 11, 17, 7, 30), notifications: .allowed).card == .headsUp)
    #expect(snapshot(s, date(2026, 11, 17, 7, 30), notifications: .denied).card == .headsUp)
    #expect(snapshot(state(), date(2026, 11, 17, 7, 30), notifications: .allowed).card == nil)
  }

  @Test func homeGoesFirstThenTheHeadsUp() {
    var s = state(chosen: false)
    s.blocks[0].place = nil
    s.places = []
    #expect(snapshot(s, date(2026, 11, 17, 8), notifications: .notAsked).card == .home)
    #expect(apply(.dismissCard(.home), &s, date(2026, 11, 17, 8)) == nil)
    #expect(snapshot(s, date(2026, 11, 17, 8), notifications: .notAsked).card == .headsUp)
  }

  @Test func notNowPutsItAwayForGood() {
    var s = state(chosen: false)
    #expect(apply(.dismissCard(.headsUp), &s, date(2026, 11, 17, 8)) == nil)
    #expect(snapshot(s, date(2026, 11, 17, 8), notifications: .notAsked).card == nil)
    #expect(snapshot(s, date(2026, 11, 24, 8), notifications: .allowed).card == nil)
    #expect(!s.dismissed(.home))
    // And nothing arrives, though iOS allows it later for Dawn's reminder.
    #expect(schedule(s, date(2026, 11, 17, 8)).isEmpty)
  }

  @Test func theCardIsQuietAtNightAndGivesWayToWarnings() {
    var s = state(chosen: false)
    run(&s, date(2026, 11, 17, 23))
    #expect(snapshot(s, date(2026, 11, 17, 23), notifications: .notAsked).card == nil)
    let off = HomeSnapshot(
      state: state(chosen: false), log: [], now: date(2026, 11, 17, 15), calendar: london,
      screenTime: false,
      notifications: .notAsked)
    #expect(off.screenTimeOff)
    #expect(off.card == nil)
    var whileUsing = state(chosen: false)
    whileUsing.location = .scheduleOnly
    #expect(snapshot(whileUsing, date(2026, 11, 17, 15), notifications: .notAsked).card == nil)
  }

  @Test func noCardOnceTheFreeNightsIsOver() {
    var s = state(purchased: false, finished: date(2026, 11, 1, 21), chosen: false)
    run(&s, date(2026, 11, 17, 15))
    #expect(snapshot(s, date(2026, 11, 17, 15), notifications: .notAsked).card == nil)
  }

  // MARK: After "Turn on" (#160)

  /// The offer's answer shows once in its place: on, with when the first one comes, or the way to
  /// iOS Settings when iOS's prompt was refused. Nothing shows while iOS is still asking.
  @Test func turnOnSaysItsOnAndWhen() {
    let s = state()
    let at = date(2026, 11, 17, 8)
    let on = HomeSnapshot(
      state: s, log: [], now: at, calendar: london, notifications: .allowed,
      headsUpTurnedOn: true)
    #expect(on.band.items == [.headsUpOn])
    #expect(on.card == nil)
    #expect(on.headsUp?.at == date(2026, 11, 17, 22, 10))
    let refused = HomeSnapshot(
      state: s, log: [], now: at, calendar: london, notifications: .denied,
      headsUpTurnedOn: true)
    #expect(refused.band.items == [.headsUpDenied])
    #expect(refused.headsUp == nil)
    let asking = HomeSnapshot(
      state: s, log: [], now: at, calendar: london, notifications: .notAsked,
      headsUpTurnedOn: true)
    #expect(asking.card == .headsUp)
    // Shown once: without the fact (after "OK", or back from the background) nothing is left.
    #expect(snapshot(s, at, notifications: .allowed).band.isEmpty)
  }

  /// D133: notifications turned off in iOS Settings after the heads-up was on. Tonight says so at
  /// a calm time, with the refused answer's card, until the heads-up is off or iOS allows them.
  @Test func aRefusalLaterIsSaidAtACalmTime() {
    var s = state()
    #expect(s.headsUp == true)
    #expect(
      snapshot(s, date(2026, 11, 17, 15), notifications: .denied).band.items == [.headsUpDenied])
    #expect(snapshot(s, date(2026, 11, 17, 21, 30), notifications: .denied).band.isEmpty)
    #expect(snapshot(s, date(2026, 11, 17, 15), notifications: .allowed).band.isEmpty)
    s.headsUp = false
    #expect(
      !snapshot(s, date(2026, 11, 17, 15), notifications: .denied).band.items.contains(
        .headsUpDenied))
  }

  /// Switched off again in Settings before "OK", it no longer says it's on.
  @Test func theAnswerFollowsTheSwitch() {
    var s = state()
    #expect(apply(.headsUp(false), &s, date(2026, 11, 17, 8)) == nil)
    let off = HomeSnapshot(
      state: s, log: [], now: date(2026, 11, 17, 8), calendar: london, notifications: .allowed,
      headsUpTurnedOn: true)
    #expect(off.band.isEmpty)
  }
}
