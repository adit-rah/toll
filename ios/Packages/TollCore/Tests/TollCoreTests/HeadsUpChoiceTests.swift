import Foundation
import Testing

@testable import TollCore

/// D132: the heads-up only when the person chose it, settled once for files from before; at most
/// one a night; none while the night waits for home and the phone is away.
struct HeadsUpChoiceTests {
  /// Set up on Monday evening with home set and the phone there, bought, the heads-up chosen.
  func state(chosen: Bool? = true) -> DuskState {
    var state = setUp()
    state.setupFinishedAt = date(2026, 11, 16, 21)
    state.trial.start = date(2026, 11, 16, 21)
    state.trial.purchased = true
    state.headsUp = chosen
    return state
  }

  func schedule(_ state: DuskState, _ now: Date) -> [HeadsUp] {
    HeadsUp.schedule(
      state, screenTime: true, permission: .allowed, now: now, calendar: london)
  }

  let later = sleepBlock(TimeWindow(start: time(23), end: time(7)))

  // MARK: Chosen

  /// Turning on Dawn's reminder lets iOS allow Dusk's notifications; the heads-up still waits.
  @Test func offUntilChosenThoughIOSAllowsIt() {
    #expect(DuskState().headsUp == false)
    var s = state(chosen: false)
    s.dawn = Dawn(on: true, reminder: true)
    let now = date(2026, 11, 17, 15)
    #expect(schedule(s, now).isEmpty)
    #expect(
      !DawnReminder.schedule(s, oled: true, permission: .allowed, now: now, calendar: london)
        .isEmpty)
    #expect(HomeSnapshot.setupOffer(s) == .headsUp)
  }

  /// Turn on, Not now and Settings' switch each answer the offer for good.
  @Test(arguments: [true, false])
  func eitherAnswerPutsTheOfferAway(on: Bool) {
    var s = state(chosen: false)
    #expect(apply(.headsUp(on), &s, date(2026, 11, 17, 8)) == nil)
    #expect(s.headsUp == on)
    #expect(s.dismissed(.headsUp))
    #expect(HomeSnapshot.setupOffer(s) == nil)
    #expect(schedule(s, date(2026, 11, 17, 8)).isEmpty == !on)
  }

  // MARK: Files from before

  func fromBefore(
    _ headsUp: Bool?, reminder: Bool, edit: (inout [String: Any]) -> Void = { _ in }
  ) throws -> DuskState {
    var json = try #require(
      try JSONSerialization.jsonObject(with: StateFixtureTests.fixture("v6")) as? [String: Any])
    json["headsUp"] = headsUp
    json["dawn"] = ["on": reminder, "reminder": reminder]
    edit(&json)
    return DuskStore.decode(try JSONSerialization.data(withJSONObject: json))
  }

  /// A build that had it on by default wrote `true` for everyone: unsettled, it plans nothing and
  /// offers nothing until the app reads iOS's answer.
  @Test func aFileFromBeforeWaitsForIOSsAnswer() throws {
    let s = try fromBefore(true, reminder: false)
    #expect(s.schema == DuskState.schema)
    #expect(s.headsUp == nil)
    #expect(schedule(s, date(2026, 11, 17, 15)).isEmpty)
    #expect(HomeSnapshot.setupOffer(s) == nil)
    #expect(WeekTurn.headsUps(s, now: date(2026, 11, 23, 12, 1), calendar: london) == nil)
    // Written and read again, it's still waiting.
    #expect(DuskStore.decode(try DuskStore.encoder.encode(s)).headsUp == nil)
  }

  /// iOS asked and Dawn's reminder off: the heads-up asked, so the person turned it on. Otherwise
  /// they never answered, or only the reminder did: off, and offered again unless put away.
  @Test(arguments: [
    (true as Bool?, false, NotificationPermission.allowed, true),
    (true, false, .denied, true),
    (true, false, .notAsked, false),
    (true, true, .allowed, false),
    (nil, false, .allowed, true),
    (nil, false, .notAsked, false),
    (false, false, .allowed, false),
  ])
  func settledOnceAgainstIOS(
    stored: Bool?, reminder: Bool, permission: NotificationPermission, kept: Bool
  ) throws {
    var s = try fromBefore(stored, reminder: reminder)
    #expect(apply(.settleHeadsUp(permission), &s, date(2026, 11, 17, 8)) == nil)
    #expect(s.headsUp == kept)
    #expect(HomeSnapshot.setupOffer(s) == (kept ? nil : .headsUp))
    // Once: a later answer from iOS changes nothing.
    #expect(apply(.settleHeadsUp(kept ? .notAsked : .allowed), &s, date(2026, 11, 17, 9)) == nil)
    #expect(s.headsUp == kept)
  }

  @Test func notNowFromBeforeStaysAway() throws {
    var s = try fromBefore(true, reminder: true) {
      $0["dismissedCards"] = ["home", "headsUp"]
    }
    #expect(apply(.settleHeadsUp(.allowed), &s, date(2026, 11, 17, 8)) == nil)
    #expect(s.headsUp == false)
    #expect(HomeSnapshot.setupOffer(s) == nil)
  }

  // MARK: Once a night

  /// Tonight's came at 10:10 pm; at 10:15 the night moves to 11 pm. No second one at 10:40.
  @Test func aLaterLockAfterTonightsCameGivesNoSecond() {
    var s = state()
    run(&s, date(2026, 11, 17, 21))
    #expect(
      s.runtime.nextHeadsUp
        == HeadsUpMark(at: date(2026, 11, 17, 22, 10), night: date(2026, 11, 17, 0)))
    #expect(apply(.saveBlock(later), &s, date(2026, 11, 17, 22, 15)) == nil)
    run(&s, date(2026, 11, 17, 22, 15))
    #expect(s.runtime.headsUpNight == date(2026, 11, 17, 0))
    #expect(schedule(s, date(2026, 11, 17, 22, 15)).first?.at == date(2026, 11, 18, 22, 40))
    #expect(s.runtime.nextHeadsUp?.at == date(2026, 11, 18, 22, 40))
  }

  /// The app's refresh plans from a file without reconciling: a mark whose time has passed counts.
  @Test func aMarkThatHasPassedCountsBeforeTheNextReconcile() {
    var s = state()
    run(&s, date(2026, 11, 17, 21))
    s.blocks[0].schedule = .everyDay(TimeWindow(start: time(23), end: time(7)))
    #expect(schedule(s, date(2026, 11, 17, 22, 15)).first?.at == date(2026, 11, 18, 22, 40))
  }

  @Test func aChangeBeforeItComesStillMovesIt() {
    var s = state()
    run(&s, date(2026, 11, 17, 21))
    #expect(apply(.saveBlock(later), &s, date(2026, 11, 17, 22)) == nil)
    run(&s, date(2026, 11, 17, 22))
    #expect(s.runtime.headsUpNight == nil)
    #expect(schedule(s, date(2026, 11, 17, 22)).first?.at == date(2026, 11, 17, 22, 40))
  }

  // MARK: Away

  /// The night waits for home and the phone is away: nothing would lock, so nothing is planned
  /// until a region event says it's back.
  @Test func noneWhileAwayFromHome() {
    var s = state()
    let now = date(2026, 11, 17, 15)
    arrive(&s, homePlace, now, inside: false)
    #expect(schedule(s, now).isEmpty)
    arrive(&s, homePlace, now, inside: true)
    #expect(schedule(s, now).count == 7)
    // Without Always the night runs on its hours anywhere (D37), and the heads-up with it.
    arrive(&s, homePlace, now, inside: false)
    s.location = .scheduleOnly
    #expect(schedule(s, now).count == 7)
    // Home not set: anywhere.
    var anywhere = state()
    anywhere.blocks[0].place = nil
    anywhere.presence = [:]
    #expect(schedule(anywhere, now).count == 7)
  }
}
