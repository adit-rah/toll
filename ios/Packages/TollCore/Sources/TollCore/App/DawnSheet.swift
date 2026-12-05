import Foundation

/// Dawn's start sheet (D123), said plainly before it starts: when the rise comes, whether the phone
/// is charging or its battery when it isn't, and whether Start is allowed.
public struct DawnSheet: Equatable, Sendable {
  public enum Power: Equatable, Sendable {
    case charging
    case unplugged(percent: Int?)
    /// Unplugged under `startBattery`: Start waits for the cable.
    case low(percent: Int?)
  }

  /// "Dawn at 6:30 am", or once the rise has begun, "Dawn started at 6:30 am".
  public var title: String
  /// "Dark until then, full light by 7:00 am."
  public var detail: String
  public var power: Power
  public var canStart: Bool

  public init(
    night: DawnNight, power: DawnPower, now: Date, calendar: Calendar,
    config: TollConfig = .defaults
  ) {
    let dawn = Copy.time(night.dawn, in: calendar)
    let end = Copy.time(night.end, in: calendar)
    if now < night.dawn {
      title = Copy.Dawn.sheetTitle(dawn)
      detail = Copy.Dawn.sheetDetail(end: end)
    } else {
      title = Copy.Dawn.sheetStarted(dawn)
      detail = Copy.Dawn.sheetStartedDetail(end: end)
    }
    canStart = DawnRules.canStart(power, config: config)
    self.power =
      power.charging
      ? .charging : canStart ? .unplugged(percent: power.percent) : .low(percent: power.percent)
  }

  /// The power line: "Charging", "Not charging · 64%", "Plug in to start · 32%".
  public var powerLine: String {
    switch power {
    case .charging: Copy.Dawn.charging
    case .unplugged(let percent): Copy.Dawn.notCharging(percent)
    case .low(let percent): Copy.Dawn.plugIn(percent)
    }
  }
}
