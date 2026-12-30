import Diary
import Foundation
import Start

/// How long someone waited for the first page, for "What happened". Only a real iPhone can say how long
/// it takes to start the app itself.
@MainActor struct OpeningTime {
  private let began: Date
  private let clock: @Sendable () -> Date

  /// Made as the app's own work begins.
  init(_ clock: @escaping @Sendable () -> Date) { (self.clock, began) = (clock, clock()) }

  /// Comes back to the main thread when the page has been handed to iPhone, since the page is drawn in one
  /// go and this waits for its turn after it.
  func note(in diary: Diary, once starter: Starter, within limit: Duration) async {
    await starter.pageIsUp(within: limit)
    let now = clock()
    guard now.timeIntervalSince(began) < limit / .seconds(1) else { return }
    func milliseconds(_ from: Date, _ to: Date) -> Int { Int(to.timeIntervalSince(from) * 1000) }
    diary.note(
      .firstPage(
        after: milliseconds(began, now),
        starting: Self.started.map { milliseconds($0, began) }))
  }

  /// When iPhone began this program. Nil when that was before anyone tapped it, or it isn't said.
  private static var started: Date? {
    guard ProcessInfo.processInfo.environment["ActivePrewarm"] != "1" else { return nil }
    var (info, size) = (kinfo_proc(), MemoryLayout<kinfo_proc>.stride)
    var asked = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
    guard sysctl(&asked, UInt32(asked.count), &info, &size, nil, 0) == 0, size > 0 else {
      return nil
    }
    let start = info.kp_proc.p_starttime
    return Date(
      timeIntervalSince1970: TimeInterval(start.tv_sec) + TimeInterval(start.tv_usec) / 1_000_000)
  }
}
