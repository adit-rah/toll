import Foundation

/// One stretch as Health holds it. Nothing here is kept or sent: it lasts as long as one reading.
public struct SleepSample: Sendable, Equatable {
  public enum Kind: Sendable, Equatable { case inBed, asleep, awake }
  public enum Device: Sendable, Equatable { case watch, other }

  public var start: Date
  public var end: Date
  public var kind: Kind
  public var device: Device
  /// The app or device that wrote it, so that two of them aren't added together.
  public var source: String
  /// Entered by hand.
  public var typed: Bool
  /// The time zone it was recorded in, when the writer said.
  public var zone: String?

  public init(
    start: Date, end: Date, kind: Kind, device: Device = .other, source: String,
    typed: Bool = false, zone: String? = nil
  ) {
    self.start = start
    self.end = end
    self.kind = kind
    self.device = device
    self.source = source
    self.typed = typed
    self.zone = zone
  }
}
