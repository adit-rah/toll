import Foundation
import Opening

extension OpeningWatch {
  /// Called where the page is drawn, once it's there. Notes that it stayed when that thread has really
  /// been free, and says so. False when it's called off first. `speed` is only for tests.
  @discardableResult
  public func watchThread(
    speed: Double = 1, isolation: isolated (any Actor)? = #isolation
  ) async -> Bool {
    var beats = ThreadBeats()
    let clock = ContinuousClock()
    while !Task.isCancelled {
      let asked = clock.now
      try? await Task.sleep(for: .seconds(ThreadBeats.every / speed))
      if Task.isCancelled { return false }
      let took = (clock.now - asked) / .seconds(1)
      if beats.answered(after: took * speed) {
        stayed()
        return true
      }
    }
    return false
  }
}
