#if os(iOS)
  @preconcurrency import CoreLocation

  /// The earlier version left iOS watching one condition for each place its lock used. Ending that
  /// lock removes them; the name is the one they were added under.
  actor PlaceMonitor {
    static let shared = PlaceMonitor()

    private var opening: Task<CLMonitor, Never>?

    func stopWatching() async {
      await stopWatching(await names())
    }

    func names() async -> [String] {
      await monitor().identifiers
    }

    func stopWatching(_ names: [String]) async {
      let monitor = await monitor()
      for identifier in names { await monitor.remove(identifier) }
    }

    private func monitor() async -> CLMonitor {
      // iOS allows one open monitor of a name. The task is kept before the first wait, so a second
      // call made while it opens gets the same one.
      let task = opening ?? Task { await CLMonitor("places") }
      opening = task
      return await task.value
    }
  }
#endif
