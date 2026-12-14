import Foundation

extension Engine {
  /// Whether this block is held waiting for Always location (#63).
  public static func waitsForAlways(_ block: Block, _ state: DuskState) -> Bool {
    block.place != nil && !block.isSleep && block.onlyAtPlace && state.location != .places
  }

  static func isAtPlace(_ block: Block, _ state: DuskState, now: Date) -> Bool {
    guard let place = block.place else { return true }
    // Without Always: on its hours anywhere (D37), unless the user chose to wait for Always (#63).
    guard state.location == .places else { return block.isSleep || !block.onlyAtPlace }
    // iOS hasn't answered for the place yet, as just after Always is given (D153): a block on now
    // (its end still ahead; an end a missed wake left behind doesn't count) keeps going until a
    // real exit, so granting Always never lifts a lock; one not on waits for the first answer,
    // home AND its hours (B-1). Two blocks at one place can differ meanwhile, as D153 says.
    guard let presence = state.presence[place] else {
      return state.runtime.active[block.id].map { now < $0 } ?? false
    }
    return presence.isInside
  }

  /// Onboarding doesn't ask where home is (D68): until it's set, the Sleep block has no place and runs
  /// on its hours wherever the phone is, the same path as without Always (D37). Setting it later saves
  /// Home and points the Sleep block at it, both as ordinary edits, so a night that's on keeps going as
  /// it started (B-3).
  static func setHome(
    _ place: Place, in state: inout DuskState, now: Date, calendar: Calendar, config: TollConfig
  ) -> CommandError? {
    guard var sleep = state.sleepBlock else { return .noSleepBlock }
    // A held edit is the user's latest word on the block; home is added to it, not to the old one.
    if case .save(let held) = state.pending[sleep.id] { sleep = held }
    if let error = apply(
      .savePlace(place), to: &state, now: now, calendar: calendar, config: config)
    {
      return error
    }
    sleep.place = place.id
    return apply(.saveBlock(sleep), to: &state, now: now, calendar: calendar, config: config)
  }

  /// The way back from "Only when I'm home" (the audit): the night runs on its hours again.
  static func useAnywhere(
    in state: inout DuskState, now: Date, calendar: Calendar, config: TollConfig
  ) -> CommandError? {
    guard var sleep = state.sleepBlock else { return .noSleepBlock }
    if case .save(let held) = state.pending[sleep.id] { sleep = held }
    sleep.place = nil
    return apply(.saveBlock(sleep), to: &state, now: now, calendar: calendar, config: config)
  }
}
