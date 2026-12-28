import Foundation
import Promises

/// What comes over from the app before this one: the apps, the usual times, the unlocks used and the
/// daytime locks. Its files are only ever read. A night that was going on when the update came isn't
/// part of it, nor a time changed for one night: the new lock starts at the next lock time.
public struct EarlierApp: Sendable, Equatable {
  /// Setup was finished, so there's a night to bring over.
  public let isSetUp: Bool
  public internal(set) var chosen: Chosen
  /// They had turned it off.
  let off: Off?
  let free: FreeNights
  let spent: Spent?

  public struct Chosen: Sendable, Equatable {
    public var usual: UsualHours?
    public var rules: NightRules
    public var apps: Apps
    /// Turned off, each with its own apps in `daytimeApps`.
    public var daytime: [DaytimeLock]
    public var daytimeApps: [UUID: Apps]
    /// Home, when the night lock worked only there. Empty otherwise.
    public var places: [SavedPlace] = []
  }

  public struct Apps: Sendable, Equatable {
    /// As iPhone gave them. Nil when they were never chosen or couldn't be read.
    public var data: Data?
    /// Nil when the file didn't say. Only iPhone can count them then.
    public var count: Int?
    public var keptOpen: Data?
  }

  struct Off: Sendable, Equatable {
    /// Nil is until they turn it on.
    let until: Date?
  }

  struct Spent: Sendable, Equatable {
    let count: Int
    /// The Monday its week began.
    let week: Date
  }

  /// On another iPhone the chosen apps mean nothing, so they have to be chosen again. The rest stays.
  public func forgettingApps() -> EarlierApp {
    var app = self
    app.chosen.apps = Apps()
    app.chosen.daytimeApps = app.chosen.daytimeApps.mapValues { _ in Apps() }
    return app
  }
}

/// What the earlier app's one file gave.
public enum EarlierReading: Sendable, Equatable {
  /// There's a file and nothing in it can be read.
  case unreadable
  case app(EarlierApp)

  public init(_ data: Data) {
    guard let found = EarlierSteps.read(data) else {
      self = .unreadable
      return
    }
    self = .app(EarlierApp(Raw(found)))
  }
}

extension UUID {
  /// The earlier app named its locks in words. The same word always gives the same id, so reading a
  /// file twice brings nothing over twice.
  init(earlier name: String) {
    if let id = UUID(uuidString: name) {
      self = id
      return
    }
    func mix(_ seed: UInt64) -> UInt64 {
      name.utf8.reduce(seed) { ($0 ^ UInt64($1)) &* 0x0000_0100_0000_01B3 }
    }
    let (a, b) = (mix(0xCBF2_9CE4_8422_2325), mix(0x9E37_79B9_7F4A_7C15))
    func byte(_ word: UInt64, _ index: UInt64) -> UInt8 {
      UInt8(truncatingIfNeeded: word >> (index * 8))
    }
    self.init(
      uuid: (
        byte(a, 0), byte(a, 1), byte(a, 2), byte(a, 3), byte(a, 4), byte(a, 5),
        byte(a, 6), byte(a, 7), byte(b, 0), byte(b, 1), byte(b, 2),
        byte(b, 3), byte(b, 4), byte(b, 5), byte(b, 6), byte(b, 7)
      ))
  }
}
