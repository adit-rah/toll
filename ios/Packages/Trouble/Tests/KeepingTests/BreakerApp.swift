import Foundation
import SavedFiles
import Testing

@testable import Keeping

let breakerFolder = URL(filePath: "/kept")
typealias BreakerChoices = [String: Int]

/// One opening of the app over a disk that outlives it.
struct BreakerApp {
  let waiting: Waiting
  let store: KeptStore<BreakerChoices>

  init(_ disk: any Disk, _ clock: TestClock = .init()) throws {
    waiting = Waiting(clock: { clock.now })
    let plan = try #require(
      SavedStore<BreakerChoices>(.plan, in: breakerFolder, disk: disk))
    let beside = try #require(
      SavedStore<WaitingSave>(.waitingPlan, in: breakerFolder, disk: disk))
    store = try #require(waiting.keep(plan, beside: beside, join: .whole()))
  }
}
