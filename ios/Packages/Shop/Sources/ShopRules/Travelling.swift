import Foundation
import Promises

/// What travels with the Apple Account, in iCloud Keychain: the windows given to someone, by a friend
/// or for nights, and the count of nights. Only what each is, never who gave it or when.
public protocol Travelling: Sendable {
  /// Every item whose name begins so. It throws when the Keychain can't be read now.
  func items(_ prefix: String) throws -> [String: Data]
  func write(_ data: Data, to name: String) throws
  func remove(_ name: String) throws
}

public enum TravelNames {
  /// A given window: this, then its id.
  public static let given = "window-gift."
  public static let nights = "window-nights"
}

extension Travelling {
  /// What travels. Nil when it can't be read now, and then nothing may be written over it.
  public func read() -> (nights: NightCount, chosen: [Held])? {
    guard let given = try? items(TravelNames.given), let counted = try? items(TravelNames.nights)
    else { return nil }
    let chosen = given.sorted { $0.key < $1.key }.map { name, data in
      let window = WindowID(rawValue: String(name.dropFirst(TravelNames.given.count)))
      let from = (try? JSONDecoder().decode(Given.self, from: data))?.from ?? .gift
      return Held(window, from)
    }
    let nights = counted[TravelNames.nights]
      .flatMap { try? JSONDecoder().decode(NightCount.self, from: $0) }
    // A count that can't be read is left as it is.
    if counted[TravelNames.nights] != nil, nights == nil { return nil }
    return (nights ?? NightCount(), chosen)
  }

  /// False when it's still there.
  public func drop(_ held: Held) -> Bool {
    (try? remove(TravelNames.given + held.window.rawValue)) != nil
  }

  /// False when it couldn't be saved.
  public func keep(_ held: Held) -> Bool {
    guard let data = try? JSONEncoder().encode(Given(from: held.from)) else { return false }
    return (try? write(data, to: TravelNames.given + held.window.rawValue)) != nil
  }

  public func keep(_ nights: NightCount) -> Bool {
    guard let data = try? JSONEncoder().encode(nights) else { return false }
    return (try? write(data, to: TravelNames.nights)) != nil
  }
}

/// What a given window's item holds.
public struct Given: Codable, Sendable, Equatable {
  public let from: Held.From

  public init(from: Held.From) { self.from = from }
}
