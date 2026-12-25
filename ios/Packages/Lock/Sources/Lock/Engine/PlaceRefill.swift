import Foundation

/// What iOS says about places, as the app hands it to the engine (D153). iOS keeps each place's
/// last answer across launches, and below Always nothing is watched, so once Always is given
/// those answers are stale until the places are added to its monitor afresh
/// (`runtime.alwaysSince`, the renewal due). Until then the foreground's refill is refused and a
/// live answer counts only if it came after Always; once renewed, every answer is fresh.
public enum PlaceRefill {
  /// A live answer from iOS. A stamp later than `now` reads as absent: a clock set back since
  /// mustn't turn every fresh answer away.
  public static func accepts(_ presence: Presence, state: some LockHost, now: Date) -> Bool {
    guard let since = state.runtime.alwaysSince, since <= now else { return true }
    return presence.at >= since
  }

  /// The monitor's last word on each place, on a foreground: one command and its cause per place
  /// whose answer differs from what the state holds; none while the renewal is due.
  public static func commands(
    _ records: [PlaceID: Presence], state: some LockHost
  ) -> [(cause: ReconcileCause, action: LockAction)] {
    guard state.runtime.alwaysSince == nil else { return [] }
    return records.sorted { $0.key.raw < $1.key.raw }.compactMap { place, presence in
      guard state.presence[place]?.isInside != presence.isInside else { return nil }
      return (presence.isInside ? .arrived : .left, .presence(place, presence))
    }
  }

  /// The places are to be added afresh to iOS's monitor: at the next launch or foreground too,
  /// if Dusk was closed before it was done.
  public static func renewalDue(_ state: some LockHost) -> Bool {
    state.runtime.alwaysSince != nil && state.location == .places
  }

  /// The places iOS should watch, as every reconcile hands them over (`Effects.places`).
  public static func watched(_ state: some LockHost) -> [Place] {
    let entitled = state.mayLock || !state.runtime.active.isEmpty
    return state.location == .places && entitled ? state.places : []
  }
}
