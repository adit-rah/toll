import Foundation
import Promises
import Stage
import StandIns

/// The pages a render can ask for, and the moment each is at.
enum DemoScene: String, CaseIterable {
  case parts, parts2, parts3, parts4, parts5, parts6, parts7, parts8, letters, goodnight
  case home, day, locked, question, keeps, plan, yourplan, friends, cantsleep, unlock, settings

  var moment: Snapshot {
    switch self {
    case .locked, .unlock, .cantsleep, .goodnight:
      .standIn(
        at: TimeOfDay(1, 14),
        state: .locked(Locked(since: Date(timeIntervalSince1970: 0))))
    case .day: .standIn(at: TimeOfDay(9, 0))
    default: .standIn(at: TimeOfDay(18, 20))
    }
  }
}

/// Stands where the app will: it gives the moment and does nothing else.
@MainActor final class DemoHost: StageHost {
  let revision = 0
  private let scene: DemoScene

  init(_ scene: DemoScene) { self.scene = scene }

  func snapshot() -> Snapshot { scene.moment }
  func carryOut(_ step: PageStep) async -> PageInput? { nil }
  func dimScreen() {}
}
