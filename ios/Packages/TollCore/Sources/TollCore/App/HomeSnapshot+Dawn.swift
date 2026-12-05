import Foundation

/// What Tonight needs to know about Dawn (D123) that the state file doesn't hold: the phone, the
/// screen, and the offer's answer, all held by the app.
public struct DawnContext: Equatable, Sendable {
  /// The phone's black is dark: not one of `dawn.lcdModels`.
  public var oled: Bool
  /// The Dawn screen is up.
  public var running: Bool
  /// The offer's "Turn on" was just tapped; held in memory until "OK" or the background.
  public var turnedOn: Bool

  public init(oled: Bool, running: Bool = false, turnedOn: Bool = false) {
    self.oled = oled
    self.running = running
    self.turnedOn = turnedOn
  }
}

extension HomeSnapshot {
  /// Start dawn's night, and the next wake for the offer's words.
  mutating func addDawn(
    _ state: DuskState, context: DawnContext?, now: Date, calendar: Calendar, config: TollConfig
  ) {
    if let context {
      startDawn = DawnRules.offer(
        state, now: now, calendar: calendar, oled: context.oled, running: context.running,
        config: config)
    }
    if card == .dawn, let sleep = state.sleepBlock,
      let bed = sleep.schedule.nextStart(after: now, calendar: calendar)
    {
      dawnEnd = sleep.schedule.occurrence(containing: bed, calendar: calendar)?.end
    }
    if var night = lastNight {
      night.dawnStopped = DawnRules.stoppedLine(
        state.dawn.run, night: night.night, calendar: calendar)
      lastNight = night
    }
  }
}
