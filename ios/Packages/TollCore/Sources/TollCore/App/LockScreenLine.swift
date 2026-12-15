import Foundation

/// The Lock Screen widget's line (D159): what Tonight's state says, in one line, so the two never
/// differ. "Apps lock at 10:00 pm", "Apps open at 7:15 am", "Paused until 11:51 pm", and the
/// other states as Tonight names them. It names no block: anyone holding the phone can read it.
public struct LockScreenLine: Hashable, Sendable {
  /// The glyph Tonight leads its state with (design §2.6).
  public enum Glyph: String, Hashable, Sendable {
    case later, locked, paused, away, off, broken, night

    init(_ hero: HomeSnapshot.Hero) {
      switch hero {
      case .tonight: self = .later
      case .blocked: self = .locked
      case .paused: self = .paused
      case .away: self = .away
      case .off, .turnedOff: self = .off
      case .screenTimeOff: self = .broken
      case .noBlocks: self = .night
      }
    }
  }

  public var glyph: Glyph
  public var text: String
  /// Another block on now, without its name: "Another block on until 5:00 pm". The rectangular
  /// widget shows it under the line.
  public var other: String?

  public init(glyph: Glyph, text: String, other: String? = nil) {
    self.glyph = glyph
    self.text = text
    self.other = other
  }

  /// Before the first unlock after a restart the state can't be read: the line claims nothing.
  public static let unread = LockScreenLine(glyph: .night, text: Copy.name)

  /// The line and the other block's, read as two sentences.
  public var spoken: String { Copy.LockScreen.spoken(text, other) }

  /// The line for the state as a reconcile at `now` left it.
  public init(_ state: DuskState, now: Date, calendar: Calendar, config: TollConfig = .defaults) {
    var hero = HomeSnapshot.hero(
      state, sleep: state.lockSleep, now: now, calendar: calendar, config: config)
    // As Tonight: Screen Time off for Dusk is the one way nothing can lock (#45). The widget
    // can't ask iOS, so it reads what the app last recorded.
    if state.setupFinishedAt != nil, state.screenTimeAllowed == false, state.trial.entitled,
      state.off(at: now) == nil
    {
      hero = .screenTimeOff
    }
    let time = { (date: Date) in Copy.time(date, in: calendar) }
    let text: String =
      switch hero {
      case .tonight(let start, _):
        Copy.LockScreen.locksAt(
          HomeSnapshot.eyebrow(hero, now: now, calendar: calendar), time(start))
      case .blocked(let until, _): Copy.LockScreen.opensAt(time(until))
      case .paused(let until, _): Copy.LockScreen.pausedUntil(time(until))
      case .away: Copy.Home.locksWhenHome
      case .off, .turnedOff: Copy.Home.isOff
      case .screenTimeOff: Copy.Home.screenTimeOffEyebrow
      case .noBlocks: Copy.Home.noBlocks
      }
    let quiet = hero == .screenTimeOff || hero.isOff
    self.init(
      glyph: Glyph(hero), text: text,
      other: quiet ? nil : Self.other(state, now: now, calendar: calendar))
  }

  /// Tonight's quiet line about other blocks (`HomeSnapshot.otherBlock`), without their names.
  static func other(_ state: DuskState, now: Date, calendar: Calendar) -> String? {
    guard state.trial.entitled || state.isBlocking, state.off(at: now) == nil else { return nil }
    let on = state.blocks.filter { !$0.isSleep }.compactMap { block in
      state.runtime.active[block.id].map { (block, $0) }
    }
    if let (_, end) = on.first(where: { state.isPaused($0.0.id) }), state.door?.block != nil,
      let until = state.door?.expiresAt
    {
      return Copy.LockScreen.otherPaused(Copy.time(min(until, end), in: calendar))
    }
    guard let end = on.map(\.1).max() else { return nil }
    let time = Copy.time(end, in: calendar)
    return on.count == 1
      ? Copy.LockScreen.otherOn(time) : Copy.Home.otherBlocksOn(on.count, until: time)
  }
}
