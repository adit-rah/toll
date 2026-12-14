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

/// D153 after review: Always given mid-lock, from Tonight's "Choose Always" or iOS Settings, never
/// lifts the night before iOS says where the phone is (B-1, B-3's spirit).
struct AlwaysMidLockTests {
  let finished = date(2026, 11, 16, 21)

  func lockedWithHome() -> DuskState {
    var s = DuskState()
    s.location = .scheduleOnly
    #expect(
      apply(
        .finishSetup(sleep: sleepBlock(place: nil), home: homePlace, trialStart: finished), &s,
        finished) == nil)
    run(&s, date(2026, 11, 17, 22, 30), .windowStart)
    #expect(s.isBlocking)
    return s
  }

  @Test func alwaysGivenDuringTheNightKeepsItLocked() {
    var s = lockedWithHome()
    #expect(apply(.location(.places), &s, date(2026, 11, 17, 23)) == nil)
    run(&s, date(2026, 11, 17, 23), .foreground)
    #expect(s.isBlocking, "presence unknown: the night that's on keeps going")
    // A real exit lifts it, as away always did.
    arrive(&s, homePlace, date(2026, 11, 17, 23, 30), inside: false)
    run(&s, date(2026, 11, 17, 23, 30), .left)
    #expect(!s.isBlocking)
  }

  /// What iOS said before Dusk watched is stale once Always is given: it reads as unknown, and
  /// the monitor's old record, refilled on the next foreground, is turned away by its date.
  @Test func anOldAwayFromBeforeAlwaysDoesntLiftIt() {
    var s = lockedWithHome()
    let morning = Presence(isInside: false, at: date(2026, 11, 17, 8))
    s.presence[homePlace.id] = morning
    let always = date(2026, 11, 17, 23)
    #expect(apply(.location(.places), &s, always) == nil)
    #expect(s.presence.isEmpty)
    // The foreground's refill from CLMonitor's kept record (`AppModel.foreground`).
    let refill = PlaceRefill.commands([homePlace.id: morning], state: s, since: always)
    #expect(refill.isEmpty)
    for (_, command) in refill { _ = apply(command, &s, always) }
    run(&s, always, .foreground)
    #expect(s.isBlocking)
    // An old "inside" doesn't hold a night either; a fresh answer from after Always counts.
    let stale = Presence(isInside: true, at: date(2026, 11, 17, 7))
    #expect(!PlaceRefill.accepts(stale, since: always))
    let fresh = Presence(isInside: false, at: date(2026, 11, 17, 23, 5))
    let left = PlaceRefill.commands([homePlace.id: fresh], state: s, since: always)
    #expect(left.map(\.cause) == [.left])
    for (cause, command) in left {
      _ = apply(command, &s, fresh.at)
      run(&s, fresh.at, cause)
    }
    #expect(!s.isBlocking)
  }

  /// With Always never seen to change, every record counts, as before D153.
  @Test func withoutAStampEveryRecordCounts() {
    #expect(PlaceRefill.accepts(Presence(isInside: true, at: .distantPast), since: nil))
  }

  /// An end a missed wake left behind isn't "on": the next evening, with the place unknown, the
  /// night waits for iOS like any night starting.
  @Test func aStaleEndIsntOnWhileThePlaceIsUnknown() {
    var s = DuskState()
    s.location = .places
    #expect(
      apply(
        .finishSetup(sleep: sleepBlock(place: nil), home: homePlace, trialStart: finished), &s,
        finished) == nil)
    s.runtime.active[BlockID("sleep")] = date(2026, 11, 17, 7)
    run(&s, date(2026, 11, 17, 22, 30), .windowStart)
    #expect(!s.isBlocking)
  }

  /// Tonight says "You're home" only once iOS has said so.
  @Test func youreHomeWaitsForIOS() {
    var s = lockedWithHome()
    #expect(apply(.location(.places), &s, date(2026, 11, 17, 23)) == nil)
    run(&s, date(2026, 11, 17, 23), .foreground)
    let unknown = HomeSnapshot(state: s, log: [], now: date(2026, 11, 17, 23), calendar: london)
    #expect(unknown.hero == .blocked(until: date(2026, 11, 18, 7), detail: ""))
    arrive(&s, homePlace, date(2026, 11, 17, 23, 1))
    run(&s, date(2026, 11, 17, 23, 1), .arrived)
    let known = HomeSnapshot(state: s, log: [], now: date(2026, 11, 17, 23, 1), calendar: london)
    #expect(known.hero == .blocked(until: date(2026, 11, 18, 7), detail: Copy.Home.youreHome))
  }

  /// A night that starts with Always and nothing from iOS yet waits for its first answer: home AND
  /// its hours (B-1). iOS answers for a place as soon as it's watched, so this is the minutes after
  /// Always is given, not a night.
  @Test func aNightStartingWithPresenceUnknownWaitsForIOS() {
    var s = DuskState()
    s.location = .places
    #expect(
      apply(
        .finishSetup(sleep: sleepBlock(place: nil), home: homePlace, trialStart: finished), &s,
        finished) == nil)
    run(&s, date(2026, 11, 17, 22, 30), .windowStart)
    #expect(!s.isBlocking)
    arrive(&s, homePlace, date(2026, 11, 17, 22, 32))
    run(&s, date(2026, 11, 17, 22, 32), .arrived)
    #expect(s.isBlocking)
  }
}

/// D153's smaller pieces: the note's link, home's fix, and the sizes' words.
struct HomeLinkAndSizeTests {
  @Test func choosingAlwaysIsOfferedOnlyOnceAndNeverWhileLocked() {
    #expect(
      LocationLink.choose(whileUsing: true, alwaysAsked: false, locked: false) == .chooseAlways)
    #expect(LocationLink.choose(whileUsing: true, alwaysAsked: true, locked: false) == .settings)
    #expect(LocationLink.choose(whileUsing: true, alwaysAsked: false, locked: true) == .settings)
    #expect(LocationLink.choose(whileUsing: false, alwaysAsked: false, locked: false) == .settings)
  }

  @Test func homesFixIsFitForSmallThenLoosensToTheDefault() {
    let home = TollConfig.defaults.home
    #expect(home.fixAccuracy(waited: 0) == (home.radiusChoices.min() ?? 0) / 3)
    #expect(home.fixAccuracy(waited: home.fixPatienceSeconds) == home.radiusMeters / 3)
    // The looser fix still lands inside the smallest circle.
    #expect(home.fixAccuracy(waited: 60) < (home.radiusChoices.min() ?? 0))
  }

  /// `HomeSizes` names each choice and says what it covers: one word and one line per size.
  @Test func everySizeHasItsWords() {
    let count = TollConfig.defaults.home.radiusChoices.count
    #expect(Copy.Setup.homeSizes.count == count)
    #expect(Copy.Setup.homeCovers.count == count)
  }
}
