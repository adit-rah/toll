import Foundation
import Testing

@testable import TollCore

/// D153: setup offers home where the phone is. Confirmed, the night waits for home from the first
/// night; not home now, Tonight offers it after the first night as before (D71); skipped, the offer
/// is put away and Settings keeps it. Only the confirmed point is ever kept (spec §9).
struct HomeInSetupTests {
  let finished = date(2026, 11, 16, 21)

  func setUp(_ answer: HomeAnswer, location: LocationMode = .places) -> DuskState {
    var state = DuskState()
    state.location = location
    let night = sleepBlock(place: nil)
    #expect(
      apply(
        .finishSetup(sleep: night, home: answer.place, trialStart: finished), &state, finished)
        == nil)
    for command in answer.commands { #expect(apply(command, &state, finished) == nil) }
    return state
  }

  @Test func homeConfirmedInSetupMakesTheFirstNightWaitForIt() {
    var s = setUp(.here(homePlace))
    #expect(s.homeIsSet)
    #expect(s.sleepBlock?.place == homePlace.id)
    #expect(s.places == [homePlace])
    run(&s, date(2026, 11, 17, 22, 30), .windowStart)
    #expect(!s.isBlocking, "away at the start: the night waits")
    arrive(&s, homePlace, date(2026, 11, 17, 23))
    run(&s, date(2026, 11, 17, 23), .arrived)
    #expect(s.isBlocking)
  }

  /// While Using only, as setup leaves it: home is kept and the night keeps its hours (D37).
  @Test func withoutAlwaysTheNightStillRunsOnItsHours() {
    var s = setUp(.here(homePlace), location: .scheduleOnly)
    #expect(s.homeIsSet)
    run(&s, date(2026, 11, 17, 22, 30), .windowStart)
    #expect(s.isBlocking)
  }

  @Test func notHomeNowKeepsNothingAndTonightOffersHomeLater() {
    let s = setUp(.notHomeNow)
    #expect(!s.homeIsSet)
    #expect(s.places.isEmpty)
    #expect(s.sleepBlock?.place == nil)
    #expect(HomeSnapshot.setupOffer(s) == .home)
  }

  @Test func skipKeepsNothingAndPutsTheOfferAway() {
    let s = setUp(.skipped)
    #expect(!s.homeIsSet)
    #expect(s.places.isEmpty)
    #expect(s.dismissed(.home))
    #expect(HomeSnapshot.setupOffer(s) != .home)
  }

  /// The draft never holds home's answer, so a closed app reopens on the home step, not past it.
  @Test func aDraftPastTheHomeStepReopensOnIt() {
    let draft = SetupDraft(
      step: .ready, asleep: ClockTime(hour: 23), wake: ClockTime(hour: 7), weekendsDiffer: false,
      weekendAsleep: ClockTime(hour: 23), weekendWake: ClockTime(hour: 7),
      before: Fit.Buffer(start: 30, target: 60), after: Fit.Buffer(start: 15, target: 30),
      health: false, estimate: nil, apps: Data([1]))
    #expect(
      draft.path(hoursValid: true, screenTime: true, appsChosen: true)
        == [.fit, .sleep, .around, .screenTime, .blocklist, .home])
  }

  /// The map's sizes (D153): the default among them, none under 100 m, and any other size read
  /// as the default.
  @Test func theHomeMapsSizesStayInARangeIOSSupports() {
    let home = TollConfig.defaults.home
    #expect(home.radiusChoices.contains(home.radiusMeters))
    #expect(home.radiusChoices == home.radiusChoices.sorted())
    #expect(home.radiusChoices.allSatisfy { (100...400).contains($0) })
    #expect(home.size(100) == 100)
    #expect(home.size(40) == home.radiusMeters)
  }
}
