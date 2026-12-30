import Foundation

/// Asks iPhone to let the app go on for a moment when it's closed right after a tap. Without it a look can
/// be held up halfway, and the monitor would have to wait for its file until the app is opened again.
enum Awake {
  /// Call what it gives back when the work is done.
  static func hold() -> @Sendable () -> Void {
    #if os(iOS)
      let done = DispatchSemaphore(value: 0)
      ProcessInfo.processInfo.performExpiringActivity(withReason: "lock") { isOver in
        if isOver { done.signal() } else { done.wait() }
      }
      return { done.signal() }
    #else
      return {}
    #endif
  }
}

extension Duration {
  var seconds: TimeInterval { self / .seconds(1) }
}
