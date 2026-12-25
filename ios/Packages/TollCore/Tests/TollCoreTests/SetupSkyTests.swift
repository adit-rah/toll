import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D156: Welcome is on Tonight's evening sky, and Ready on the sky Tonight opens with once Done is
/// tapped, so the last setup screen and the first Tonight are one place.
struct SetupSkyTests {
  let config = TollConfig.defaults
  let night = sleepBlock(place: nil)

  /// What the app's Done makes of the state, and the Tonight it then shows.
  func tonightAfterDone(
    _ state: DuskState, trialStart: Date, history: [PastNight] = [], at now: Date
  ) -> TonightSky {
    var after = state
    #expect(
      apply(.finishSetup(sleep: night, home: nil, trialStart: trialStart), &after, now) == nil)
    Engine.reconcile(&after, wall: now, monotonic: boot(now), calendar: london, cause: .edit)
    return HomeSnapshot(state: after, log: [], now: now, calendar: london, history: history).sky
  }

  func ready(
    _ state: DuskState = DuskState(), trialStart: Date, history: [PastNight] = [], at now: Date
  ) -> TonightSky {
    TonightSky.ready(
      state: state, sleep: night, trialStart: trialStart, log: [], history: history, now: now,
      calendar: london)
  }

  /// Welcome is the evening at every hour, with a first sky's stars and its nebula.
  @Test func welcomeIsTheEveningWithTheFirstStars() {
    let sky = TonightSky.welcome()
    #expect(sky.light == .evening)
    #expect(sky.nights == 0)
    #expect(sky.nebula)
    #expect(sky.field.count == config.sky.tonightStarsFrom)
    #expect(sky == TonightSky(nights: 0, light: .evening))
  }

  /// Ready's sky is the hour's, as Tonight's is.
  @Test(arguments: [
    (13, TonightSky.Light.day), (19, .evening), (23, .night), (5, .morning),
  ])
  func readyTakesTheHoursLight(_ hour: Int, _ light: TonightSky.Light) {
    let now = date(2026, 12, 14, hour, 55)
    #expect(ready(trialStart: now, at: now).light == light)
  }

  /// The first Tonight after Done draws exactly Ready's sky: light, stars and nebula.
  @Test(arguments: [13, 19, 23, 5])
  func readyIsTheFirstTonightsSky(_ hour: Int) {
    let now = date(2026, 12, 14, hour, 55)
    let sky = ready(trialStart: now, at: now)
    #expect(sky == tonightAfterDone(DuskState(), trialStart: now, at: now))
    #expect(sky.nebula)
    #expect(sky.field.count == config.sky.tonightStarsFrom)
  }

  /// Free nights already used on this phone, not bought: Tonight will be off, so Ready's sky has
  /// no nebula, as Tonight's won't (D145).
  @Test func freeNightsUsedMeansNoNebula() {
    let now = date(2026, 12, 14, 19, 55)
    let started = date(2026, 11, 1, 20)
    let sky = ready(trialStart: started, at: now)
    #expect(!sky.nebula)
    #expect(sky == tonightAfterDone(DuskState(), trialStart: started, at: now))

    var bought = DuskState()
    bought.trial.purchased = true
    #expect(ready(bought, trialStart: started, at: now).nebula)
  }

  /// Nights kept from before a reinstall (D143) light Ready's stars as they will Tonight's.
  @Test func keptNightsLightTheSameStars() {
    let now = date(2026, 12, 14, 19, 55)
    let kept = (0..<30).map { PastNight(night: date(2026, 10, 1 + $0, 0), ran: true) }
    let sky = ready(trialStart: now, history: kept, at: now)
    #expect(sky.nights == 30)
    #expect(sky == tonightAfterDone(DuskState(), trialStart: now, history: kept, at: now))
  }
}
