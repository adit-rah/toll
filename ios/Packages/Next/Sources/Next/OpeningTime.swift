import Diary
import Foundation
import Start

/// How long someone waited for the first page, for "What happened". Only a real iPhone can say how long
/// it takes to start the app itself.
@MainActor struct OpeningTime {
  private let starting: Starting
  private let began: ContinuousClock.Instant

  /// Made as the app's own work begins. The app had been running for `age` seconds at `first`.
  init(isAhead: Bool, age: TimeInterval?, at first: ContinuousClock.Instant) {
    let now = ContinuousClock.now
    began = now
    starting = Starting(age.map { $0 + (now - first) / .seconds(1) }, isAhead: isAhead)
  }

  /// Comes back to the main thread when the page has been handed to iPhone, since the page is drawn in one
  /// go and this waits for its turn after it.
  func note(in diary: Diary, once starter: Starter, within limit: Duration) async {
    await starter.pageIsUp(within: limit)
    let took = ContinuousClock.now - began
    if took < limit { diary.note(.firstPage(after: Int(took / .milliseconds(1)), starting)) }
  }
}
