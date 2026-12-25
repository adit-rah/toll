import Foundation

/// The lock's tunables. Starting values, expected to change; nothing else in the lock holds a number.
public struct LockConfig: Codable, Sendable, Equatable {
  public struct Home: Codable, Sendable, Equatable {
    public init() {}
    /// Home's circle unless the person picks another size (D153). Apple gives no minimum for a
    /// region, but iOS reports a crossing only once the phone is a cushion past the edge (about
    /// 200 m for testing, in its guide), so a smaller circle doesn't tell home apart any sooner;
    /// it only lets a poor fix at home land outside it. Kept until the device rows measure 100.
    public var radiusMeters = 150.0
    /// The sizes the home map offers, smallest first (D153): inside the 1–400 m Apple says work
    /// better, and no smaller than 100 m until a phone shows arrivals and departures hold there.
    public var radiusChoices: [Double] = [100, 150, 300]

    /// How long the home map waits for a fix fit for its smallest size before taking one fit for
    /// the default (D153).
    public var fixPatienceSeconds = 8.0

    /// A size the home map offers, or the default for any other.
    public func size(_ meters: Double) -> Double {
      radiusChoices.contains(meters) ? meters : radiusMeters
    }

    /// The least accurate fix that may place home after waiting this long: a third of the
    /// smallest size, so Small's edge is where the person thinks it is; after the patience, a
    /// third of the default, which still puts home well inside a Small circle (D153).
    public func fixAccuracy(waited seconds: Double) -> Double {
      let size = seconds < fixPatienceSeconds ? radiusChoices.min() ?? radiusMeters : radiusMeters
      return size / 3
    }
  }

  public struct Door: Codable, Sendable, Equatable {
    public init() {}
    /// The wait before a pause (D67); cancelling it costs nothing. The night's, and a new block's.
    public var waitSeconds = 60
    /// How long a block's shield lifts for (D67). The night's, and a new block's.
    public var minutes = 10
    public var regretSeconds = 120
    /// What a day block may choose instead (D136); the night keeps the two above.
    public var waitChoices = [30, 60, 120, 300]
    public var minuteChoices = [5, 10, 15, 30]
    /// The pause's DeviceActivity interval runs this much past its minutes, so its end backs up
    /// the warning that ends it (D31).
    public var backupMinutes = 5
  }

  public struct Unlocks: Codable, Sendable, Equatable {
    public init() {}
    /// Pauses a week: each block's own, the night's and a new block's to start with (D136).
    public var max = 3
    /// What a block may choose, 0 being none (D136).
    public var weekly = 0...7
    /// The weekday whose night starts a new week of pauses (`Calendar` numbering, 1 = Sunday): 2 is
    /// Monday (D67). Unused pauses don't carry over.
    public var refillWeekday = 2
  }

  public struct Blocks: Codable, Sendable, Equatable {
    public init() {}
    /// The canvas draws seven on Blocks · 8 time windows; windows are the limit that bites (D45).
    public var max = 8
    /// Across every block (D29); iOS refuses a shield of more than 50 by name.
    public var maxApps = 40
    /// Apps and sites one block keeps open inside its categories (D140), counted apart from
    /// `maxApps`: they're the category's exceptions, not shielded by name. A few is the need (a
    /// ride, a messaging or a medical app), and the list stays short enough to read.
    public var maxKeptOpen = 10
    /// Distinct time windows across every block: each needs a window and a sweep schedule, and
    /// DeviceActivity monitors at most 20 (docs/architecture.md).
    public var maxWindows = 8
    /// A block's name fits one line on the block screen's title (#62).
    public var maxNameLength = 24
  }

  /// Which locks were on time, and the nights Your sleep counts them over (`LockRule`, #313).
  /// Starting values, to be checked against real nights: iOS wakes the monitor late.
  public struct Record: Codable, Sendable, Equatable {
    public init() {}
    /// A lock this many minutes after it was due is still on time.
    public var lateMinutes = 5
    /// After an arrival home past the start: the lock follows the place, not a schedule.
    public var arrivalMinutes = 10
    public var nights = 30
  }

  /// The sweep after each window (D14, D130): one DeviceActivity interval that wakes the monitor at
  /// its start, at its warning and at its end, so no shield outlives its night (B-4) though one or
  /// two of the wakes are missed or come while the phone is off.
  public struct Sweep: Codable, Sendable, Equatable {
    public init() {}
    /// Its start, after the window's end, so the two never come together.
    public var delayMinutes = 1
    /// Its warning, from its start: the second chance, where the sweep used to end.
    public var warningMinutes = 15
    /// Its length: the end is a last chance for a phone that was off through the first two.
    public var minutes = 120

    /// From a window's end to the sweep's last wake: a late end line still counts with its night
    /// (`NightKeys`, D140).
    public var reach: TimeInterval { TimeInterval((delayMinutes + minutes) * 60) }
  }

  /// With nothing on, the wall clock ahead of the monotonic anchor by more than this was set
  /// forward: night ends are noted only up to the anchored time, so setting the clock forward and
  /// back can't skip a night (D13, D130).
  public struct Clock: Codable, Sendable, Equatable {
    public init() {}
    public var jumpMinutes = 5
    /// The window turning active this soon after the launch's wake doesn't wake the engine again
    /// (`LaunchWake`, D158): nothing has had time to change.
    public var launchRepeatSeconds = 5.0
  }

  /// Turning Dusk off from Settings (D141).
  public struct Off: Codable, Sendable, Equatable {
    public init() {}
    /// "For a week" comes back on when the night this many nights on, tonight's the first, ends.
    public var weekNights = 7
    /// An ended turn off is kept this many days, for the nights' dots and records, unless the free
    /// nights are still counting: then until they end or Dusk is bought.
    public var keepDays = 14
    /// At most this many kept, the oldest dropped first.
    public var kept = 30
  }

  /// The daily wake just after noon (`WeekTurn`).
  public struct Noon: Codable, Sendable, Equatable {
    public init() {}
    /// The monitor wakes this many minutes after noon every day (#127), so Monday's judgement runs
    /// with Dusk closed. The week turns at noon (D70); a wake a moment early would still be in the
    /// old week.
    public var delayMinutes = 1
  }

  public var home = Home()
  public var door = Door()
  public var unlocks = Unlocks()
  public var blocks = Blocks()
  public var record = Record()
  public var sweep = Sweep()
  public var clock = Clock()
  public var off = Off()
  public var noon = Noon()

  public init() {}

  public static let defaults = LockConfig()
}

/// The numbers a `LockHost` runs by: the lock's own, or a larger set that holds them.
public protocol LockConfigured: Sendable {
  static var defaults: Self { get }
  var lock: LockConfig { get }
}

extension LockConfig: LockConfigured {
  public var lock: LockConfig { self }
}
