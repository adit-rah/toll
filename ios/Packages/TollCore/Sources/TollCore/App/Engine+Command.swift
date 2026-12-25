import Foundation

extension Engine {
  /// Performs any command: the lock's go to the lock, and the rest change what's kept beside it.
  @discardableResult
  public static func apply(
    _ command: Command, to state: inout DuskState, now: Date, calendar: Calendar,
    config: TollConfig = .defaults
  ) -> CommandError? {
    switch command {
    case .lock(let action):
      let error = act(action, on: &state, now: now, calendar: calendar, config: config.lock)
      if case .screenTime(false) = action, state.setupFinishedAt != nil {
        state.gap.tally.screenTimeOff = true
        state.after.tally.screenTimeOff = true
      }
      return error
    case .finishSetup(let sleep, let home, let trialStart, let fit):
      let isNew = state.setupFinishedAt == nil
      if let error = act(
        .finishSetup(sleep: sleep, home: home), on: &state, now: now, calendar: calendar,
        config: config.lock)
      {
        return error
      }
      state.trial.start = state.trial.start ?? trialStart
      // A new install locks a gap before sleep from its first night (D76), and the buffer after
      // waking it chose (#144).
      if isNew {
        (state.gap, state.after) =
          fit.map { Fit.install($0, config: config) }
          ?? (.newInstall(config), .none(target: config.after.target))
        state.health = fit?.health ?? false
      }
    case .dismissCard(let card):
      switch card {
      // Monday's card is this week's; next week's change shows again.
      case .gapWeek: GapRules.seen(&state)
      case .gapOffer: state.gap.offered = false
      default: state.dismissedCards.insert(card.rawValue)
      }
    case .putAwayLastNight(let night):
      state.lastNightSeen = night
    case .gap(let setting):
      GapRules.set(setting, &state, now: now, calendar: calendar, config: config)
    case .keepGap:
      GapRules.keep(&state, now: now, calendar: calendar, config: config)
    case .buffer(let side, let setting, let target):
      GapRules.set(
        side, setting, target: target, &state, now: now, calendar: calendar, config: config)
    case .fit(let fit):
      return Fit.apply(fit, to: &state, now: now, calendar: calendar, config: config)
    case .health(let health):
      state.health = health
    case .helpers(let helpers):
      state.helpers = helpers
      state.helpers.breathMinutes = helpers.breath(config)
    case .headsUp(let on):
      HeadsUp.choose(on, in: &state)
    case .settleHeadsUp(let permission):
      HeadsUp.settle(permission, in: &state)
    case .dawn(let change):
      DawnRules.apply(change, to: &state, now: now, calendar: calendar, config: config)
    case .timing(let on):
      state.timing.on = on
    case .hold(let hold, let generator):
      TimingRules.choose(
        hold, generator: generator, &state, now: now, calendar: calendar, config: config)
    case .trialStart(let start):
      state.trial.start = state.trial.start.map { min($0, start) } ?? start
    case .store(let reading):
      StoreReading.apply(reading, to: &state.trial, now: now, config: config)
    case .flow(let id, let version, let outcome):
      for next in Flows.record(id, version: version, outcome, in: &state, now: now, config: config)
      {
        _ = apply(next, to: &state, now: now, calendar: calendar, config: config)
      }
    }
    return nil
  }
}
