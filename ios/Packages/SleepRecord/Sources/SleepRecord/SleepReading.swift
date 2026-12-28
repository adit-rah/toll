import Foundation
import Promises

/// Sleep, as whoever starts the app asks for it. Both calls come back by themselves in bounded time.
public protocol SleepReading: Sendable {
  /// iPhone's sheet, if it hasn't been shown. It never says what was answered: iPhone doesn't tell
  /// a refusal from having nothing.
  func ask() async
  /// True when iPhone has something left to ask about, as after an update that reads more than it did.
  /// Nil when nobody has chosen Health yet, or it can't be told.
  func hasMoreToAsk() async -> Bool?
  /// The nights of the last `Numbers.keptDays`. Nil when they can't be read just now, as with the
  /// phone locked; empty when nothing was found.
  func nights(at now: Date) async -> [SleepDay]?
  /// When today's daylight counted as going outside. Nil without a watch that records it.
  func outside(at now: Date) async -> Date?
  /// Fires when Health's sleep changes while the app runs.
  func changes() -> AsyncStream<Void>
}

extension SleepReading {
  public func hasMoreToAsk() async -> Bool? { nil }
  public func outside(at now: Date) async -> Date? { nil }
}

/// Nights someone else made up, for trying what reads them.
public struct MadeUpSleep: SleepReading {
  private let held: [SleepDay]?

  /// Nil stands for a Health that can't be read.
  public init(_ nights: [SleepDay]?) { held = nights }

  public func ask() async {}
  public func nights(at now: Date) async -> [SleepDay]? { held?.filter { $0.wake <= now } }
  public func changes() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
}
