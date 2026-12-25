import Foundation

/// The one part that sets iPhone's alarms, and says what iPhone holds. It and the lock never read each
/// other, so either still works when the other breaks.
public protocol AlarmPart: Sendable {
  /// Makes iPhone's alarms match what's wanted now, then says which iPhone lists. Call it when the app
  /// opens and after anything changes, and keep the answer as the fact `alarmsHeld`. When nobody can
  /// tell what's wanted, the alarms already set stay as they are.
  func update(for snapshot: Snapshot) async -> AlarmsHeld

  /// "Delete everything": takes away every alarm, one that's ringing too. Call it before the files go.
  /// False when iPhone still lists one.
  func deleteAll(at now: Date) async -> Bool
}

/// The alarms iPhone itself listed, the last time it was asked. "Alarm on" is said from this and never
/// from what someone chose.
public struct AlarmsHeld: Codable, Sendable, Equatable {
  /// Every moment in the week ahead that iPhone will ring at.
  public let rings: [Date]
  /// Why one that's wanted isn't among them.
  public let trouble: Trouble?

  public init(rings: [Date], trouble: Trouble? = nil) {
    self.rings = rings
    self.trouble = trouble
  }

  public enum Trouble: String, Codable, Sendable, CaseIterable {
    case notAsked, notAllowed
    /// iPhone said yes to alarms and still doesn't hold this one.
    case notSet
  }
}

extension FactKey where Value == AlarmsHeld {
  public static var alarmsHeld: Self { .init("alarms.held") }
}

extension FactKey where Value == Night {
  /// The night whose morning matters: a second alarm rings.
  public static var bigDay: Self { .init("big.day") }
}
