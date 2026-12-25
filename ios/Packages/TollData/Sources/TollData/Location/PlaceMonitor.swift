@preconcurrency import CoreLocation

/// The earlier version left iOS watching one condition for each place its lock used. Ending that
/// lock removes them; the name is the one they were added under.
public actor PlaceMonitor {
  public static let shared = PlaceMonitor()

  private var opening: Task<CLMonitor, Never>?

  public func stopWatching() async {
    // iOS allows one open monitor of a name. The task is kept before the first wait, so a second
    // call made while it opens gets the same one.
    let task = opening ?? Task { await CLMonitor("places") }
    opening = task
    let monitor = await task.value
    for identifier in await monitor.identifiers { await monitor.remove(identifier) }
  }
}
