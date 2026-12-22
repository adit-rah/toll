import Foundation

/// The sky setup starts and ends on (D156). Welcome is on Tonight's evening; Ready is on the sky
/// Tonight opens with once Done is tapped, so the last setup screen and the first Tonight are one
/// place: the same light, the same stars, and the nebula only where Tonight will have one.
extension TonightSky {
  /// Welcome's sky: the evening at any hour, with the stars of a sky no night has lit yet. Nothing
  /// is set up, so it's the same for everyone.
  public static func welcome(config: TollConfig = .defaults) -> TonightSky {
    TonightSky(nights: 0, light: .evening, config: config)
  }

  /// Ready's sky: Tonight's as Done will leave the state, with this night as the night's block and
  /// the free nights' start the Keychain holds. Its light is the hour's, its stars every night
  /// already lit (a reinstall keeps its own, D143), and it has no nebula when Dusk will be off,
  /// as after free nights already used.
  public static func ready(
    state: DuskState, sleep: Block, trialStart: Date, log: [Transition], history: [PastNight],
    now: Date, calendar: Calendar, config: TollConfig = .defaults
  ) -> TonightSky {
    var after = state
    Engine.apply(
      .finishSetup(sleep: sleep, home: nil, trialStart: trialStart, fit: nil), to: &after,
      now: now, calendar: calendar, config: config)
    Engine.reconcile(
      &after, wall: now, monotonic: nil, calendar: calendar, cause: .edit, config: config)
    return HomeSnapshot(
      state: after, log: log, now: now, calendar: calendar, config: config, history: history
    ).sky
  }
}
