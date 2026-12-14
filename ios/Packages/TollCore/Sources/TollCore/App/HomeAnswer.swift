import Foundation

/// Setup's home step (D153): the point confirmed where the phone is, not home now, or skipped.
/// Not home right now leaves Tonight's home card to offer it after the first night (D71); Skip puts the
/// card away, and Settings keeps "Only when I'm home".
public enum HomeAnswer: Equatable, Sendable {
  case here(Place)
  case notHomeNow
  case skipped

  /// The one point kept, and only once confirmed (spec §9).
  public var place: Place? {
    if case .here(let place) = self { return place }
    return nil
  }

  /// What setup's Done sends after `finishSetup`.
  public var commands: [Command] {
    self == .skipped ? [.dismissCard(.home)] : []
  }
}
