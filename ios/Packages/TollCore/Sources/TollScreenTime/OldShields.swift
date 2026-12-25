#if os(iOS)
  @preconcurrency import DeviceActivity
  @preconcurrency import ManagedSettings
  import Lock
  import TollCore

  /// Takes down every shield and stops every timer the earlier version set, its own leftovers
  /// included.
  public enum OldShields {
    public static func lift() {
      let center = DeviceActivityCenter()
      let timers = center.activities
      let others = timers.filter { OtherTimers.owns($0.rawValue) }
      // With none of another's, every timer goes, even if the list couldn't be read.
      if others.isEmpty {
        center.stopMonitoring()
      } else {
        center.stopMonitoring(timers.filter { !others.contains($0) })
      }
      ShieldAdapter().apply(.off)
      ManagedSettingsStore(named: TollLeftovers.tollStore).clearAllSettings()
    }

    /// Whether the lock was ended, lifting again if so: what each extension asks before it does
    /// anything.
    public static func liftIfEnded() -> Bool {
      guard EndedLock.isSet() else { return false }
      lift()
      return true
    }
  }
#endif
