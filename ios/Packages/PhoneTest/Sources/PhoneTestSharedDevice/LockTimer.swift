#if os(iOS)
  @preconcurrency import DeviceActivity
  import Foundation
  import os
  import PhoneTest
  import WidgetKit

  /// The monitor extension's whole class: `final class Monitor: PhoneTestMonitor {}`.
  open class PhoneTestMonitor: DeviceActivityMonitor {
    override open func intervalWillEndWarning(for activity: DeviceActivityName) {
      super.intervalWillEndWarning(for: activity)
      if activity == TestLock.Timer.five.activity { Self.wake(Self.lockAgain) }
    }

    override open func intervalDidEnd(for activity: DeviceActivityName) {
      super.intervalDidEnd(for: activity)
      switch activity {
      // A second chance, should the warning never come.
      case TestLock.Timer.five.activity: Self.wake(Self.lockAgain)
      case TestLock.Timer.update.activity: Self.wake(Self.open)
      default: break
      }
    }

    /// Written before and after, so a wake that iPhone killed for memory shows.
    private static func wake(_ work: () -> Void) {
      Journal.add("memory.woke")
      work()
      WidgetCenter.shared.reloadAllTimelines()
      Journal.add("memory.done", ["freeKB": "\(os_proc_available_memory() / 1024)"])
    }

    private static func lockAgain() {
      guard let five = TestLock.pending(.five) else { return }
      TestLock.lock()
      let late = Int(Date().timeIntervalSince(five.due))
      Journal.add(
        "five.locked",
        ["late": "\(late)", "restarted": five.boot == Phone.boot ? "0" : "1"])
      TestLock.finish(.five)
    }

    /// The app clears what's pending once it has seen the apps open.
    private static func open() {
      guard let update = TestLock.pending(.update) else { return }
      TestLock.unlock()
      Journal.add(
        "update.unlocked", ["late": "\(max(0, Int(Date().timeIntervalSince(update.due))))"])
    }
  }
#endif
