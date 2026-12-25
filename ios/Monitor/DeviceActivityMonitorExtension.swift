@preconcurrency import DeviceActivity
import Foundation
import TollCore
import TollScreenTime

/// Wakes on every block window's edges, the sweep after each, the week's turn (#127), the door and
/// the end of a lock from another time zone (D148). Keeps under ~6 MB:
/// TollCore only (spec §5). Every wake reconciles, so a late or missing callback is corrected by the
/// next; names that are not ours are stopped (decisions D28). A sweep's start also records the night
/// that just ended, reading only the end of each log (#140). A wake after a night's end that can't
/// read the state, before the first unlock after a restart, still lifts the shield when no window
/// holds now (B-4, D130). Once the person has ended the lock (`EndedLock`), a wake only lifts.
final class DeviceActivityMonitorExtension: DeviceActivityMonitor {
  override func intervalDidStart(for activity: DeviceActivityName) {
    super.intervalDidStart(for: activity)
    if PhoneTestWake.took(activity, .start) { return }
    defer { PhoneTestWake.keep() }
    if OldShields.liftIfEnded() { return }
    switch Activity(activity) {
    case .window: Coordinator.live().wake(.windowStart)
    case .sweep: Coordinator.live().wake(.sweepStart).recordNight()
    case .turn: Coordinator.live().turn()
    case .door: Coordinator.live().wake(.doorStart)
    // A lock from another time zone ends now (D148): as a window's end does.
    case .hold: Coordinator.live().wake(.windowEnd)
    case .unknown: DeviceActivityCenter().stopMonitoring([activity])
    }
  }

  override func intervalDidEnd(for activity: DeviceActivityName) {
    super.intervalDidEnd(for: activity)
    if PhoneTestWake.took(activity, .end) { return }
    defer { PhoneTestWake.keep() }
    if OldShields.liftIfEnded() { return }
    switch Activity(activity) {
    case .window: Coordinator.live().wake(.windowEnd)
    case .sweep: Coordinator.live().wake(.sweepEnd)
    // A second chance, should the start come before the first unlock.
    case .turn: Coordinator.live().turn()
    case .door: Coordinator.live().wake(.doorEnd)
    case .hold: Coordinator.live().wake(.windowEnd)
    case .unknown: DeviceActivityCenter().stopMonitoring([activity])
    }
  }

  /// The door's warning is its timer: it fires at the door's minutes (D31). The sweep's, and the
  /// hold's, is a second chance 15 minutes in, before its end two hours on (D130, D148).
  override func intervalWillEndWarning(for activity: DeviceActivityName) {
    super.intervalWillEndWarning(for: activity)
    if PhoneTestWake.took(activity, .warning) { return }
    defer { PhoneTestWake.keep() }
    if OldShields.liftIfEnded() { return }
    switch Activity(activity) {
    case .door: Coordinator.live().wake(.doorEnd)
    case .sweep: Coordinator.live().wake(.sweepEnd)
    case .hold: Coordinator.live().wake(.windowEnd)
    case .window, .turn, .unknown: break
    }
  }
}
