import Diary
import Foundation

/// Notes when the app kept the screen waiting, with what was tapped on the line above it. It's told by
/// the main thread each time it wakes and goes back to sleep, so it costs nothing in between.
@MainActor final class StillWatch {
  /// A few frames missed, which is about where it begins to be seen.
  private static let least = 0.05
  /// So that one bad stretch doesn't push the taps before it out of the diary.
  private static let apart = 1.0

  private let diary: Diary
  private var woke: TimeInterval?
  private var noted = -TimeInterval.infinity

  init(_ diary: Diary) {
    self.diary = diary
    // Before anything else that hears of waking, and after the last thing drawn before sleep.
    hear(.afterWaiting, CFIndex.min) { $0.woke = ProcessInfo.processInfo.systemUptime }
    hear(.beforeWaiting, CFIndex.max) { $0.sleeps() }
  }

  private func hear(
    _ activity: CFRunLoopActivity, _ order: CFIndex,
    _ tell: @escaping @MainActor (StillWatch) -> Void
  ) {
    let observer = CFRunLoopObserverCreateWithHandler(nil, activity.rawValue, true, order) {
      [weak self] _, _ in
      MainActor.assumeIsolated { if let self { tell(self) } }
    }
    CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
  }

  private func sleeps() {
    guard let woke else { return }
    self.woke = nil
    let now = ProcessInfo.processInfo.systemUptime
    guard now - woke >= Self.least, now - noted >= Self.apart else { return }
    noted = now
    diary.note(.stoodStill(Int((now - woke) * 1000)))
  }
}
