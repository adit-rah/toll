@preconcurrency import CoreLocation

/// The earlier version left iOS watching one condition for each place its lock used. Ending that
/// lock removes them; the name is the one they were added under.
public enum PlaceMonitor {
  public static func stopWatching() async {
    let monitor = await CLMonitor("places")
    for identifier in await monitor.identifiers { await monitor.remove(identifier) }
  }
}
