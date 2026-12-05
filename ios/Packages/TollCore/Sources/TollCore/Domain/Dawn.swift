import Foundation

/// Dawn (D123): Dusk left open on the charger keeps the screen dark, then brightens it before the
/// night ends. The person turns it on once; each night it starts only when they tap Start dawn.
public struct Dawn: Codable, Hashable, Sendable {
  /// Turned on from Tonight's offer or Settings › Dawn: Start dawn shows during the night's hours.
  public var on = false
  /// The reminder at bed, switched on by the person in Settings › Dawn.
  public var reminder = false
  /// The latest night's run, replaced each night, so last night's card can say why it stopped.
  public var run: DawnRun?

  public init(on: Bool = false, reminder: Bool = false, run: DawnRun? = nil) {
    self.on = on
    self.reminder = reminder
    self.run = run
  }
}

/// One night's Dawn: when it started and how it ended. Open while the Dawn screen is up.
public struct DawnRun: Codable, Hashable, Sendable {
  public enum Stop: String, Codable, Hashable, Sendable {
    /// The night ended and the morning's light held its time, or the person tapped Done.
    case ended
    /// The person held to leave, or used VoiceOver's Leave dawn.
    case left
    /// Dusk left the front: the home gesture, the lock button.
    case closed
    /// Unplugged, the battery reached `dawn.stopBattery`.
    case battery
    /// iOS reported the phone critically hot.
    case heat

    /// Stopped by something other than the person or the morning: last night's card says so.
    public var tellsMorning: Bool { self == .closed || self == .battery || self == .heat }
  }

  /// The night's key, noon to noon.
  public var night: Date
  public var started: Date
  public var stop: Stop?
  public var stoppedAt: Date?

  public init(night: Date, started: Date, stop: Stop? = nil, stoppedAt: Date? = nil) {
    self.night = night
    self.started = started
    self.stop = stop
    self.stoppedAt = stoppedAt
  }

  public var isOpen: Bool { stop == nil }
}

/// A change to Dawn, from Tonight, its start sheet, the Dawn screen or Settings.
public enum DawnChange: Hashable, Sendable {
  /// Off takes the reminder with it.
  case on(Bool)
  case reminder(Bool)
  /// Start dawn: this night's run begins now.
  case start
  /// The run ends; only the first stop counts.
  case stop(DawnRun.Stop)
}

/// The battery as iOS reports it. `level` is nil when iOS can't say (the simulator).
public struct DawnPower: Hashable, Sendable {
  public var level: Double?
  /// On a charger, charging or full.
  public var charging: Bool

  public init(level: Double?, charging: Bool) {
    self.level = level
    self.charging = charging
  }

  /// The level as a whole percent, when known.
  public var percent: Int? { level.map { Int(($0 * 100).rounded()) } }
}

/// `ProcessInfo.ThermalState`, in Dusk's terms.
public enum DawnHeat: Int, Comparable, Hashable, Sendable {
  case nominal, fair, serious, critical

  public static func < (lhs: DawnHeat, rhs: DawnHeat) -> Bool { lhs.rawValue < rhs.rawValue }
}
