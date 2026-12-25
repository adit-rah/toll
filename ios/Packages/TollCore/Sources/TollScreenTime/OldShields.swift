#if os(iOS)
  @preconcurrency import DeviceActivity
  @preconcurrency import ManagedSettings
  import TollCore

  /// Takes down every shield and stops every timer the earlier version set, its own leftovers
  /// included.
  public enum OldShields {
    public static func lift() {
      DeviceActivityCenter().stopMonitoring()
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
