import Foundation

/// When a night's heads-up is due, and which night it's for (D132).
public struct HeadsUpMark: Codable, Hashable, Sendable {
  public var at: Date
  /// The night's noon-to-noon key.
  public var night: Date

  public init(at: Date, night: Date) {
    self.at = at
    self.night = night
  }
}

/// The heads-up only when the person chose it, and at most once a night (D132).
extension HeadsUp {
  /// The person's answer, from Tonight's offer or Settings: either way the offer is put away, and
  /// Settings keeps the switch.
  static func choose(_ on: Bool, in state: inout DuskState) {
    state.headsUp = on
    state.dismissedCards.insert(TonightCard.headsUp.rawValue)
  }

  /// A file from a build that had the heads-up on by default (`Migration.v6to7`), settled once
  /// against iOS's answer. Only the heads-up and Dawn's reminder ever ask iOS, so with iOS asked and
  /// the reminder off, the person turned the heads-up on: it stays on. Otherwise it's off, and
  /// Tonight offers it unless it was put away.
  static func settle(_ permission: NotificationPermission, in state: inout DuskState) {
    guard state.headsUp == nil else { return }
    state.headsUp = permission != .notAsked && !state.dawn.reminder
  }

  /// Whether the night's block would lock where the phone is now: the lock's own rule (D37), on
  /// the place a held edit gives the coming nights.
  static func atHome(_ state: DuskState, now: Date) -> Bool {
    guard var sleep = state.sleepBlock else { return true }
    if case .save(let draft) = state.pending[sleep.id] { sleep = draft }
    return Engine.isAtPlace(sleep, state, now: now)
  }

  /// The latest night whose heads-up time has passed, under any plan written since.
  static func warned(_ state: DuskState, now: Date) -> Date? {
    let due = state.runtime.nextHeadsUp.flatMap { $0.at <= now ? $0.night : nil }
    return [state.runtime.headsUpNight, due].compactMap { $0 }.max()
  }

  /// Before a reconcile changes anything: a heads-up time that passed since the last one is kept.
  static func note(_ state: inout DuskState, now: Date) {
    state.runtime.headsUpNight = warned(state, now: now)
  }

  /// After it: the next heads-up as the state now plans it, sent or not, so the next reconcile
  /// knows when it has passed. Unsent ones count too: a night is never warned late.
  static func mark(_ state: inout DuskState, now: Date, calendar: Calendar, config: TollConfig) {
    let next = nights(
      state, screenTime: state.screenTimeAllowed != false, now: now, calendar: calendar,
      config: config
    ).first
    state.runtime.nextHeadsUp = next.map {
      HeadsUpMark(at: $0.at, night: nightKey($0.start, calendar))
    }
  }
}
