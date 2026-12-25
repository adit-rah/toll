import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D123: Dawn's offer in Tonight's band and its answer, Start dawn and last night's line on
/// Tonight, and the reminder at bed beside the heads-up.
struct DawnPlanTests {
  /// Set up on Monday evening with home set and the gap offered away, bought.
  func state(dawn: Bool = false, reminder: Bool = false) -> DuskState {
    var state = setUp()
    state.setupFinishedAt = date(2026, 11, 16, 21)
    state.trial.start = date(2026, 11, 16, 21)
    state.trial.purchased = true
    state.gap = .growing(from: 30, to: 60)
    state.dawn = Dawn(on: dawn, reminder: reminder)
    return state
  }

  func home(
    _ state: DuskState, _ now: Date, oled: Bool = true, running: Bool = false,
    turnedOn: Bool = false, log: [Transition] = []
  ) -> HomeSnapshot {
    HomeSnapshot(
      state: state, log: log, now: now, calendar: london, notifications: .allowed,
      dawn: DawnContext(oled: oled, running: running, turnedOn: turnedOn))
  }

  func plain(_ text: String?) -> String? { text?.replacingOccurrences(of: "\u{202F}", with: " ") }

  // MARK: The offer

  @Test func offeredAfterTheOtherOffersAtACalmTime() {
    let afternoon = date(2026, 11, 17, 15)
    let offer = home(state(), afternoon)
    #expect(offer.card == .dawn)
    #expect(offer.band.card?.kind == .setup)
    #expect(plain(offer.dawnEnd.map { Copy.time($0, in: london) }) == "7:00 am")
    // Not in the night's hour, nor while home is still to offer.
    #expect(home(state(), date(2026, 11, 17, 21, 30)).card == nil)
    var homeNotSet = state()
    homeNotSet.blocks[0].place = nil
    #expect(home(homeNotSet, afternoon).card == .home)
  }

  @Test func notOfferedOnLCDOnceOnOrPutAway() {
    let afternoon = date(2026, 11, 17, 15)
    #expect(home(state(), afternoon, oled: false).card == nil)
    #expect(home(state(dawn: true), afternoon).card == nil)
    var putAway = state()
    apply(.dismissCard(.dawn), &putAway, afternoon)
    #expect(home(putAway, afternoon).card == nil)
    // Without anything known about the phone, nothing is offered.
    let unknown = HomeSnapshot(state: state(), log: [], now: afternoon, calendar: london)
    #expect(unknown.card == nil)
  }

  @Test func turnOnIsAnsweredOnceInTheOffersPlace() {
    let afternoon = date(2026, 11, 17, 15)
    let answer = home(state(dawn: true), afternoon, turnedOn: true)
    #expect(answer.band.card == .dawnOn)
    #expect(home(state(dawn: true), afternoon).band.card == nil)
  }

  // MARK: Start dawn and last night

  @Test func startDawnShowsInTheNightsHoursOnly() {
    #expect(home(state(dawn: true), date(2026, 11, 17, 15)).startDawn == nil)
    let gap = home(state(dawn: true), date(2026, 11, 17, 22, 15))
    #expect(gap.startDawn?.end == date(2026, 11, 18, 7))
    #expect(home(state(dawn: true), date(2026, 11, 17, 23), running: true).startDawn == nil)
    #expect(home(state(), date(2026, 11, 17, 23)).startDawn == nil)
  }

  @Test func lastNightsCardCarriesTheStop() {
    var s = state(dawn: true)
    s.dawn.run = DawnRun(
      night: date(2026, 11, 16, 0), started: date(2026, 11, 16, 23), stop: .battery,
      stoppedAt: date(2026, 11, 17, 2, 14))
    let log = [
      Transition(
        at: date(2026, 11, 16, 22), cause: .windowStart, blockOn: true, changed: true, home: true,
        inWindow: true, entitled: true),
      Transition(
        at: date(2026, 11, 17, 7), cause: .windowEnd, blockOn: false, changed: true, home: true,
        inWindow: false, entitled: true),
    ]
    let morning = home(s, date(2026, 11, 17, 8, 10), log: log)
    #expect(
      plain(morning.lastNight?.dawnStopped) == "Dawn stopped at 2:14 am: the battery was at 20%")
  }

  // MARK: The reminder at bed

  func reminders(
    _ state: DuskState, _ now: Date, oled: Bool = true,
    permission: NotificationPermission = .allowed
  ) -> [DawnReminder] {
    DawnReminder.schedule(state, oled: oled, permission: permission, now: now, calendar: london)
  }

  @Test func atBedForTheNextSevenNights() {
    let plan = reminders(state(dawn: true, reminder: true), date(2026, 11, 17, 15))
    #expect(plan.count == 7)
    #expect(plan.first?.at == date(2026, 11, 17, 22, 30))
    #expect(plan.last?.at == date(2026, 11, 23, 22, 30))
    #expect(plain(plan.first?.title) == "Bed at 10:30 pm")
    #expect(plan.first?.body == "Start dawn and leave Dusk open on the charger.")
    #expect(
      plan.first?.identifier == "dawn-\(Int(date(2026, 11, 17, 22, 30).timeIntervalSince1970))")
  }

  @Test func onlyWhenSwitchedOnOnAnOLEDPhoneAndAllowed() {
    let now = date(2026, 11, 17, 15)
    #expect(reminders(state(dawn: true), now).isEmpty)
    #expect(reminders(state(dawn: true, reminder: true), now, oled: false).isEmpty)
    #expect(reminders(state(dawn: true, reminder: true), now, permission: .denied).isEmpty)
    #expect(reminders(state(dawn: true, reminder: true), now, permission: .notAsked).isEmpty)
  }

  @Test func duringTheNightTheNextIsTomorrows() {
    var s = state(dawn: true, reminder: true)
    run(&s, date(2026, 11, 17, 23))
    let plan = reminders(s, date(2026, 11, 17, 23))
    #expect(plan.first?.at == date(2026, 11, 18, 22, 30))
  }

  /// In the 30-minute gap the night is already on, and bed is still to come: a plan made then, as
  /// any command or the app's refresh makes one, keeps tonight's reminder (D132).
  @Test func inTheGapTonightsStaysInThePlan() {
    var s = state(dawn: true, reminder: true)
    run(&s, date(2026, 11, 17, 22, 15))
    #expect(s.isBlocking)
    let plan = reminders(s, date(2026, 11, 17, 22, 15))
    #expect(plan.first?.at == date(2026, 11, 17, 22, 30))
    #expect(plan.dropFirst().first?.at == date(2026, 11, 18, 22, 30))
    #expect(plan.count == 7)
    // A later bed held for the night's end leaves tonight's where it was, and moves the rest.
    let later = sleepBlock(TimeWindow(start: time(23), end: time(7)))
    #expect(apply(.saveBlock(later), &s, date(2026, 11, 17, 22, 16)) == nil)
    let held = reminders(s, date(2026, 11, 17, 22, 16))
    #expect(held.first?.at == date(2026, 11, 17, 22, 30))
    #expect(held.dropFirst().first?.at == date(2026, 11, 18, 23))
  }

  @Test func noneAfterTheFreeNights() {
    var s = state(dawn: true, reminder: true)
    s.trial.purchased = false
    let plan = reminders(s, date(2026, 11, 17, 15))
    #expect(plan.count < 7)
    #expect(plan.allSatisfy { $0.at < date(2026, 11, 24, 0) })
  }

  @Test func theWeeksTurnHandsThemBackWithTheHeadsUps() {
    let s = state(dawn: true, reminder: true)
    let now = date(2026, 11, 23, 12, 1)
    #expect(
      WeekTurn.dawnReminders(s, now: now, calendar: london).first?.at == date(2026, 11, 23, 22, 30))
    #expect(WeekTurn.dawnReminders(state(), now: now, calendar: london).isEmpty)
  }

  @Test func configMatchesTheSpec() {
    let dawn = TollConfig.defaults.dawn
    #expect(dawn.minutes == 30)
    #expect(dawn.afterMinutes == 30)
    #expect(dawn.startBattery == 0.4)
    #expect(dawn.stopBattery == 0.2)
    #expect(dawn.holdSeconds == 3)
    #expect(dawn.tapSeconds == 10)
    #expect(dawn.previewSeconds == 15)
  }
}
