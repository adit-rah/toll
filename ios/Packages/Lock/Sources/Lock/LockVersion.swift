/// Which version of the lock ran. Every night record holds it, under `dusk.lock_version`, so
/// nights can be counted for one version alone.
public enum LockVersion {
  /// Raise it with every change to when apps lock or unlock, however small. A change that only moves
  /// or renames code leaves it.
  public static let current = 1
}
