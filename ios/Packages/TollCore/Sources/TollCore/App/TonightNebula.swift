import Foundation

/// Tonight's nebula (D145, the founder's request): a soft cloud of the hour's colours behind the
/// stars that drifts very slowly, so the sky feels alive without anything to watch. Design §2.5
/// has its row. The clouds' places and colours are the view's; how far and how fast they drift,
/// and when they hold still, are here.
public enum TonightNebula {
  /// Where a cloud has drifted after `seconds`, in points from its place: round a slow, uneven
  /// loop, never more than `tonightNebulaDrift` across or 60% of it down, so it comes back
  /// without ever retracing. `phase` (0 to 2π) keeps clouds out of step.
  public static func drift(seconds: Double, phase: Double, config: TollConfig = .defaults)
    -> (x: Double, y: Double)
  {
    let sky = config.sky
    let turn = 2 * Double.pi * seconds / max(1, sky.tonightNebulaPeriod) + phase
    return (
      sky.tonightNebulaDrift * sin(turn), sky.tonightNebulaDrift * 0.6 * sin(turn * 0.77 + 1.3)
    )
  }

  /// The fastest a cloud moves, in points a second.
  public static func topSpeed(config: TollConfig = .defaults) -> Double {
    let sky = config.sky
    let rate = 2 * Double.pi / max(1, sky.tonightNebulaPeriod)
    return sky.tonightNebulaDrift * rate * (1 + 0.6 * 0.77)
  }

  /// Whether the clouds move now: only in Dark (Light's sky is a still wash), only while Tonight
  /// is on screen, and never with Reduce Motion, Low Power Mode, or while Dusk is off.
  public static func moves(
    sky: TonightSky, dark: Bool, onScreen: Bool, reduceMotion: Bool, lowPower: Bool
  ) -> Bool {
    sky.nebula && dark && onScreen && !reduceMotion && !lowPower
  }
}
