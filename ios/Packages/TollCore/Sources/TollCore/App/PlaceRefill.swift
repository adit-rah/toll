import Foundation

/// What iOS says about places, as the app hands it to the engine (D153). iOS keeps each place's
/// last answer across launches, and below Always nothing is watched, so a record from before
/// Always was last given is stale: it could lift a night locked at home, or hold one while away.
/// Only answers from after `since`, the moment Always was last given (nil: never seen to change),
/// are taken; until a fresh one comes the place is unknown (`Engine.isAtPlace`).
public enum PlaceRefill {
  public static func accepts(_ presence: Presence, since: Date?) -> Bool {
    since.map { presence.at >= $0 } ?? true
  }

  /// The monitor's last word on each place, on a foreground: one command and its cause per place
  /// whose fresh answer differs from what the state holds.
  public static func commands(
    _ records: [PlaceID: Presence], state: DuskState, since: Date?
  ) -> [(cause: ReconcileCause, command: Command)] {
    records.sorted { $0.key.raw < $1.key.raw }.compactMap { place, presence in
      guard accepts(presence, since: since),
        state.presence[place]?.isInside != presence.isInside
      else { return nil }
      return (presence.isInside ? .arrived : .left, .presence(place, presence))
    }
  }
}
