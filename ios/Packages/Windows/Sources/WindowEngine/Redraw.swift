import Foundation
import Promises

/// When the still parts of a picture next change. The living thing keeps its own time.
public enum Redraw {
  public static func next(after now: Date, span: Span?) -> Date {
    guard let span else { return now.addingTimeInterval(60) }
    // Locked, only the stars move, and barely.
    if span.contains(now) { return min(span.unlock, now.addingTimeInterval(600)) }
    let left = span.lock.timeIntervalSince(now)
    guard left > 0 else { return now.addingTimeInterval(60) }
    let near = Tuning.lastMinutes * 60
    let step = left <= near ? 5 : min(60, left - near)
    return min(span.lock, now.addingTimeInterval(max(1, step)))
  }
}
