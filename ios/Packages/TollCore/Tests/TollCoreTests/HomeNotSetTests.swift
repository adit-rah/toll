import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D68: onboarding sets no home. The night runs on its hours anywhere until home is set from Tonight's
/// card or Settings; then it's the usual home × night × entitled (B-1).
struct HomeNotSetTests {
  let sleepID = BlockID("sleep")

  /// Set up as onboarding leaves it: the Sleep block with no place, location never asked.
  func fresh(finished: Date = date(2026, 11, 16, 21)) -> DuskState {
    var state = DuskState()
    state.blocks = [sleepBlock(place: nil)]
    state.setupFinishedAt = finished
    state.trial.start = finished
    return state
  }

  // MARK: The engine

  @Test(arguments: [LocationMode.places, .scheduleOnly])
  func theNightRunsOnItsHoursWhereverThePhoneIs(location: LocationMode) {
    var s = fresh()
    s.location = location
    run(&s, date(2026, 11, 17, 22, 30), .windowStart)
    #expect(s.runtime.active[sleepID] == date(2026, 11, 18, 7))
    run(&s, date(2026, 11, 18, 7), .windowEnd)
    #expect(!s.isBlocking)
  }

  @Test func settingHomeMakesTheNightWaitForIt() {
    var s = fresh()
    #expect(!s.homeIsSet)
    #expect(apply(.setHome(homePlace), &s, date(2026, 11, 17, 15)) == nil)
    #expect(s.homeIsSet)
    #expect(s.sleepBlock?.place == homePlace.id)
    #expect(s.places == [homePlace])
    run(&s, date(2026, 11, 17, 22, 30), .windowStart)
    #expect(!s.isBlocking)
    arrive(&s, homePlace, date(2026, 11, 17, 23))
    let effects = run(&s, date(2026, 11, 17, 23), .arrived)
    #expect(s.isBlocking)
    #expect(effects.places == [homePlace])
  }

  @Test func settingHomeDuringTheNightWaitsUntilItEnds() {
    var s = fresh()
    run(&s, date(2026, 11, 17, 23))
    #expect(apply(.setHome(homePlace), &s, date(2026, 11, 17, 23, 30)) == nil)
    #expect(s.sleepBlock?.place == nil)
    #expect(s.homeIsSet)
    // Away from the new home, tonight still runs as it started (B-3).
    run(&s, date(2026, 11, 18, 2))
    #expect(s.isBlocking)
    run(&s, date(2026, 11, 18, 7, 5))
    #expect(s.sleepBlock?.place == homePlace.id)
    #expect(s.pending.isEmpty)
  }

  @Test func settingHomeKeepsAnEditThatWasWaiting() {
    var s = fresh()
    run(&s, date(2026, 11, 17, 23))
    var later = sleepBlock(TimeWindow(start: time(23), end: time(7)), place: nil)
    later.appCount = 4
    #expect(apply(.saveBlock(later), &s, date(2026, 11, 17, 23, 10)) == nil)
    #expect(apply(.setHome(homePlace), &s, date(2026, 11, 17, 23, 30)) == nil)
    guard case .save(let held) = s.pending[sleepID] else {
      Issue.record("no held edit")
      return
    }
    #expect(held.schedule == .everyDay(TimeWindow(start: time(23), end: time(7))))
    #expect(held.place == homePlace.id)
  }

  @Test func movingASetHomeKeepsOnePlace() {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 10, 20)
    var moved = homePlace
    moved.latitude = 51.6
    #expect(apply(.setHome(moved), &s, date(2026, 11, 17, 15)) == nil)
    #expect(s.places == [moved])
    #expect(s.sleepBlock?.place == homePlace.id)
  }

  /// The way back to anywhere (the audit): home stays saved, the night stops waiting for it, and
  /// during the night the change waits for its end, which Settings shows.
  @Test func useAnywhereUndoesHome() {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 10, 20)
    #expect(apply(.useAnywhere, &s, date(2026, 11, 17, 15)) == nil)
    #expect(!s.homeIsSet && s.sleepBlock?.place == nil)
    #expect(s.places == [homePlace])
    #expect(s.homeChangeAt == nil)

    var night = setUp()
    night.setupFinishedAt = date(2026, 11, 10, 20)
    run(&night, date(2026, 11, 17, 23))
    #expect(apply(.useAnywhere, &night, date(2026, 11, 17, 23, 30)) == nil)
    #expect(!night.homeIsSet)
    #expect(night.sleepBlock?.place == homePlace.id)
    #expect(night.homeChangeAt == date(2026, 11, 18, 7))
    // Tonight's hero says it too, beside what's true tonight (#129).
    run(&night, date(2026, 11, 18, 7, 5))
    #expect(night.sleepBlock?.place == nil && night.homeChangeAt == nil)
  }

  /// Settings' last night is the night's own, with its day, not the latest of any block.
  @Test func lastNightIsTheNights() throws {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 10, 20)
    s.blocks.append(studyBlock())
    func line(_ at: Date, _ active: [BlockID]) -> Transition {
      Transition(
        at: at, cause: .windowStart, blockOn: !active.isEmpty, changed: true, home: true,
        inWindow: true, entitled: true, active: active)
    }
    let log = [
      line(date(2026, 11, 16, 22, 30), [sleepID]), line(date(2026, 11, 17, 7), []),
      line(date(2026, 11, 17, 9), [BlockID("study")]), line(date(2026, 11, 17, 17), []),
    ]
    let last = try #require(
      PastNight.latest(
        history: [], state: s, log: log, now: date(2026, 11, 17, 18), calendar: london))
    #expect(last.night == date(2026, 11, 16, 0))
    #expect(last.start == date(2026, 11, 16, 22, 30) && last.end == date(2026, 11, 17, 7))
  }

  @Test func settingHomeNeedsTheSleepBlock() {
    var s = DuskState()
    #expect(apply(.setHome(homePlace), &s, date(2026, 11, 17, 15)) == .noSleepBlock)
    #expect(s.places.isEmpty)
  }

  // MARK: Tonight

  @Test func dismissingTheCardPutsItAwayForGood() {
    var s = fresh()
    #expect(apply(.dismissCard(.home), &s, date(2026, 11, 17, 8)) == nil)
    #expect(s.dismissed(.home))
    // The next offer, the heads-up, takes its place (D132).
  }

  // MARK: The state file

  @Test func filesFromBeforeTheCardStillLoad() throws {
    let state = fresh()
    var json = try #require(
      try JSONSerialization.jsonObject(with: DuskStore.encoder.encode(state)) as? [String: Any])
    json["dismissedCards"] = nil
    let loaded = DuskStore.decode(try JSONSerialization.data(withJSONObject: json))
    #expect(loaded.dismissedCards.isEmpty)
    #expect(loaded.blocks == state.blocks)
  }

  @Test func aCardKindFromALaterBuildDoesNotStopTheFileLoading() throws {
    var state = fresh()
    state.dismissedCards = ["someLaterCard"]
    let loaded = DuskStore.decode(try DuskStore.encoder.encode(state))
    #expect(loaded.dismissedCards == ["someLaterCard"])
    #expect(!loaded.dismissed(.home))
    #expect(loaded.blocks.count == 1)
  }

  // MARK: Setup's picture of the night
}
