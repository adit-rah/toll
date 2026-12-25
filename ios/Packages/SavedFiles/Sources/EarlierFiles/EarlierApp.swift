import Foundation
import Promises

/// What the app before this one had saved, in today's terms. Its files are only ever read.
public struct EarlierApp: Sendable, Equatable {
  /// The version of the file, 1 to 15, and whether something newer than all of them wrote it.
  public let schema: Int
  public let isNewer: Bool
  /// Setup was finished, so there's a night to bring over.
  public let isSetUp: Bool
  /// What was in force.
  public let chosen: Chosen
  /// The same with the changes that were waiting for apps to unlock. Nil when none were.
  public let later: Chosen?
  /// Why it wasn't locking, if it wasn't meant to.
  public let stopped: Stopped?
  /// Which places they were at, as iPhone last said.
  public let seen: [Seen]
  /// They had chosen a reminder before the lock.
  public let wantsReminder: Bool

  let running: [Running]
  let opened: Opened?
  let spent: Spent?
  let margins: Margins

  public struct Chosen: Sendable, Equatable {
    public var usual: UsualHours?
    public var rules: NightRules
    public var apps: Apps
    public var daytime: [DaytimeLock]
    /// The apps of the daytime locks that have other ones than the night.
    public var daytimeApps: [UUID: Apps]
    public var places: [SavedPlace]
  }

  public struct Apps: Sendable, Equatable {
    /// As iPhone gave them. Nil when they were never chosen or couldn't be read.
    public var data: Data?
    /// Nil when the file didn't say. Only iPhone can count them then.
    public var count: Int?
    public var keptOpen: Data?
  }

  public enum Stopped: Sendable, Equatable {
    /// They turned it off, until then or until they turn it on.
    case turnedOff(since: Date, until: Date?)
    /// It had stopped locking by itself.
    case ranOut
  }

  public struct Seen: Sendable, Equatable {
    public let place: UUID
    public let isInside: Bool
    public let at: Date
  }

  struct Running: Sendable, Equatable {
    /// Nil is the night.
    let daytime: UUID?
    let until: Date
  }

  struct Opened: Sendable, Equatable {
    let from: Date
    let until: Date
    /// Nil is the night, `daytime` one of the others, and `every` a file from before each had its own.
    let isNight: Bool
  }

  struct Spent: Sendable, Equatable {
    let count: Int
    /// The Monday its week began.
    let week: Date
  }
}

/// What the earlier app's one file gave.
public enum EarlierReading: Sendable, Equatable {
  /// There's a file and nothing in it can be read. It says nothing about whether apps are locked.
  case unreadable
  case app(EarlierApp)

  public init(_ data: Data) {
    guard let found = EarlierSteps.read(data) else {
      self = .unreadable
      return
    }
    self = .app(EarlierApp(found))
  }
}

extension UUID {
  /// The earlier app named its places and locks in words. The same word always gives the same id, so
  /// reading a file twice brings nothing over twice. The lock works them out the same way.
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
