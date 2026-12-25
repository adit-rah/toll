import Foundation

/// Seconds since boot, counting sleep, tagged with the boot it belongs to. Only comparable within a boot.
public struct MonotonicInstant: Codable, Hashable, Sendable {
  public var bootID: String
  public var seconds: Double

  public init(bootID: String, seconds: Double) {
    self.bootID = bootID
    self.seconds = seconds
  }
}

/// All time enters through here so waits and days are testable and the monotonic guard (G-9) is possible.
public protocol TollClock: Sendable {
  var now: Date { get }
  var monotonic: MonotonicInstant? { get }
  var timeZone: TimeZone { get }
}
