import Foundation
import Promises
import StandIns
import Words

/// Test data: screens from the pictures, and pages that show every part.
enum DemoPages: Feature {
  static let pages = DemoScene.allCases.map { PageID($0.rawValue) }

  struct State: Equatable {
    var chosen: Set<String> = ["track", "free"]
  }

  static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  static func tap(_ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot)
    -> [PageStep]
  {
    switch input {
    // The unlock page answers, so a render shows that a tap arrived.
    case .choose(_, "urgent"), .choose(_, "five"):
      return [.go(PageID(DemoScene.day.rawValue))]
    case .choose(_, "awake"): return [.go(PageID(DemoScene.cantsleep.rawValue))]
    case .choose(_, let choice):
      state.chosen.formSymmetricDifference([choice])
    case .tap("sleep-help"): return [.go(PageID(DemoScene.cantsleep.rawValue))]
    case .tap("keep") where page.rawValue == DemoScene.unlock.rawValue: return [.close]
    case .tap("unlock"): return [.go(PageID(DemoScene.unlock.rawValue))]
    default: break
    }
    return []
  }

  static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    switch DemoScene(rawValue: id.rawValue) ?? .parts {
    case .home, .day: home(id)
    case .locked: locked(id)
    case .question: question(id)
    case .keeps: keeps(id, state)
    case .plan: plan(id)
    case .yourplan: yourPlan(id)
    case .friends: friends(id)
    case .cantsleep: cantSleep(id)
    case .unlock: unlock(id)
    case .settings: settings(id)
    case .letters: letters(id)
    case .parts: parts1(id)
    case .parts2: parts2(id, now)
    case .parts3: parts3(id, now)
    case .parts4: parts4(id, now)
    case .parts5: parts5(id, now)
    case .parts6: parts6(id, now)
    case .parts7: parts7(id)
    case .parts8: parts8(id)
    case .goodnight: goodnight(id)
    }
  }
}

func say(_ text: String) -> Phrase { Phrase(text) }
