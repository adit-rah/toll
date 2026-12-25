import Foundation
import Promises

/// Sleep, as whoever starts the app asks for it. Both calls come back by themselves in bounded time.
public protocol SleepReading: Sendable {
  /// iPhone's sheet, if it hasn't been shown. It never says what was answered: iPhone doesn't tell
  /// a refusal from having nothing.
  func ask() async
  /// The nights of the last `Numbers.keptDays`. Nil when they can't be read just now, as with the
  /// phone locked; empty when nothing was found.
  func nights(at now: Date) async -> [SleepDay]?
  /// Fires when Health's sleep changes while the app runs.
  func changes() -> AsyncStream<Void>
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
