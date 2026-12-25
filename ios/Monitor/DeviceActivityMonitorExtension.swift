@preconcurrency import DeviceActivity
import LockDevice

/// iPhone runs this for each of the lock's timers. It loads the lock and nothing else, because it has
/// about 6 MB.
final class DeviceActivityMonitorExtension: DeviceActivityMonitor {
  override func intervalDidStart(for activity: DeviceActivityName) {
    super.intervalDidStart(for: activity)
    if PhoneTestWake.took(activity) { return }
    PhoneTestWake.saw(activity, "start")
    LockHere.look(.timer(activity.rawValue, isStart: true))
  }

  override func intervalWillEndWarning(for activity: DeviceActivityName) {
    super.intervalWillEndWarning(for: activity)
    PhoneTestWake.saw(activity, "warning")
    LockHere.look(.timer(activity.rawValue, isStart: false))
  }

  override func intervalDidEnd(for activity: DeviceActivityName) {
    super.intervalDidEnd(for: activity)
    PhoneTestWake.saw(activity, "end")
    LockHere.look(.timer(activity.rawValue, isStart: false))
  }
}
