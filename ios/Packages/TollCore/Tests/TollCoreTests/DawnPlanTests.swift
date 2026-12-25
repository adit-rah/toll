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

  func plain(_ text: String?) -> String? { text?.replacingOccurrences(of: "\u{202F}", with: " ") }

  // MARK: The offer

  // MARK: Start dawn and last night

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
