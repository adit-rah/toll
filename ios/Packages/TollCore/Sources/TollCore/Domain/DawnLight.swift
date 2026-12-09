import Foundation

/// Dawn's light at any instant, worked out from the clock alone (D123, design §2.5), so starting
/// late picks up where the rise already is and nothing loops or reverses. Before the rise the
/// screen is black at the lowest brightness; over the rise a glow climbs from the bottom edge and
/// warms from deep red through amber to warm white while the brightness climbs to full; then full
/// light holds past the night's end.
public struct DawnLight: Equatable, Sendable {
  public enum Phase: Equatable, Sendable {
    /// Black, the lowest brightness, nothing drawn.
    case dark
    case rising
    /// Full warm light, after the night's end, with the time and Done.
    case morning
    /// The morning's hold is over: the screen goes back to Auto-Lock.
    case over
  }

  public var phase: Phase
  /// How far the rise has gone: 0 at its start, 1 at the night's end.
  public var progress: Double
  /// How much of the whole screen has taken the colour, so the end is the colour edge to edge.
  /// Later than the brightness, so the top of the screen stays dark while the glow climbs, as the
  /// sky overhead does.
  public var wash: Double
  /// Where the colour is: 0 deep red, 0.5 amber, 1 warm white.
  public var warmth: Double
  /// Screen brightness: 0 the lowest, 1 full.
  public var brightness: Double

  /// The glow's soft top edge, as a share of the screen's height from the bottom.
  public var glow: Double { progress }

  public static let dark = DawnLight(phase: .dark, progress: 0, wash: 0, warmth: 0, brightness: 0)

  static func full(_ phase: Phase) -> DawnLight {
    DawnLight(phase: phase, progress: 1, wash: 1, warmth: 1, brightness: 1)
  }

  /// The rise at a share of its length, 0 to 1.
  public static func rising(_ share: Double, config: TollConfig.Dawn = TollConfig.defaults.dawn)
    -> DawnLight
  {
    let share = min(1, max(0, share))
    let late = pow(share, config.curve)
    return DawnLight(
      phase: .rising, progress: share, wash: late * late,
      warmth: pow(share, config.warmthCurve), brightness: late)
  }

  /// The light at `now` for a night that ends at `end` (wake).
  public static func at(
    _ now: Date, end: Date, config: TollConfig.Dawn = TollConfig.defaults.dawn
  ) -> DawnLight {
    let rise = TimeInterval(config.minutes * 60)
    let start = end.addingTimeInterval(-rise)
    if now < start { return .dark }
    if now < end { return rising(now.timeIntervalSince(start) / rise, config: config) }
    let hold = end.addingTimeInterval(TimeInterval(config.afterMinutes * 60))
    return full(now < hold ? .morning : .over)
  }

  /// When the rise starts, for a night that ends at `end`.
  public static func start(end: Date, config: TollConfig.Dawn = TollConfig.defaults.dawn) -> Date {
    end.addingTimeInterval(-TimeInterval(config.minutes * 60))
  }

  /// Settings › Dawn's See it: the same light compressed into `previewSeconds`, dark first, then
  /// the rise, then full light, then over.
  public static func preview(
    _ elapsed: TimeInterval, config: TollConfig.Dawn = TollConfig.defaults.dawn
  ) -> DawnLight {
    let total = TimeInterval(config.previewSeconds)
    let dark = total * config.previewDark
    let rise = total * (1 - config.previewDark - config.previewFull)
    if elapsed < dark { return .dark }
    if elapsed < dark + rise { return rising((elapsed - dark) / rise, config: config) }
    return full(elapsed < total ? .morning : .over)
  }

  /// The brightness Dawn leaves the screen at when it hands it back (D134): leaving, Done, the
  /// morning's end, or Dusk about to leave the front. In the dark part, dim (`leaveBrightness`, or
  /// the person's own if that's dimmer), since the room is dark; from the rise on, the person's.
  public static func handBack(
    _ phase: Phase, personal: Double, config: TollConfig.Dawn = TollConfig.defaults.dawn
  ) -> Double {
    phase == .dark ? min(personal, config.leaveBrightness) : personal
  }

  /// The brightness kept at or under `ceiling`: while the phone is seriously hot it stops rising.
  public func held(under ceiling: Double?) -> DawnLight {
    guard let ceiling else { return self }
    var light = self
    light.brightness = min(brightness, ceiling)
    return light
  }
}
