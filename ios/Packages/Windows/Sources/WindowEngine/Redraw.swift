import Foundation
import Promises

/// When the still parts of a picture next change. The living thing keeps its own time.
public enum Redraw {
  public static func next(after now: Date, span: Span?) -> Date {
    guard let span else { return now.addingTimeInterval(60) }
    // Locked, only the stars move, and barely.
    if span.contains(now) { return min(span.unlock, now.addingTimeInterval(600)) }
    let left = span.lock.timeIntervalSince(now)
    let since = now.timeIntervalSince(span.unlock)
    // While the light comes up, and in its last minutes.
    if since >= 0, since < Tuning.riseMinutes * 60 { return now.addingTimeInterval(5) }
    guard left > 0 else { return now.addingTimeInterval(60) }
    let near = Tuning.lastMinutes * 60
    let step = left <= near ? 5 : min(60, left - near)
    return min(span.lock, now.addingTimeInterval(max(1, step)))
  }

  /// The moment to draw the still parts at. A few seconds change nothing anyone can see, so a page that's
  /// drawn again meanwhile gets the very same picture. A lock or an unlock is never drawn late.
  public static func still(_ now: Date, span: Span?) -> Date {
    let seconds = now.timeIntervalSinceReferenceDate
    let step = Date(timeIntervalSinceReferenceDate: (seconds / 5).rounded(.down) * 5)
    return [span?.lock, span?.unlock].compactMap { $0 }.filter { $0 <= now }.reduce(step, max)
  }
}
