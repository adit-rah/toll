import Promises
import ScreenCheck
import StandIns
import Testing
import Words

@testable import WindowPages

@Suite struct WindowTests {
  private let open = Snapshot.standIn()

  private let locked = Snapshot.standIn(at: .init(23, 30), state: .due)

  private func state(looking id: String) -> WindowFeature.State {
    var state = WindowFeature.State()
    _ = WindowFeature.tap(.choose("free", id), on: .windows, &state, open)
    return state
  }

  @Test func theWordsPass() {
    #expect(WordCheck.findings(in: WindowWords.self).isEmpty)
  }

  @Test func theRobotFindsNothing() {
    let robot = Robot(WindowFeature.self, at: Moments.all)
    #expect(robot.faults.sorted() == [])
    #expect(robot.opens == [])
  }

  @Test func theThreeAreShownAndTheOneInUseIsMarked() {
    var now = open
    now.window = .openSea
    let page = WindowFeature.page(.windows, .init(), now)
    let marked = page.parts.contains {
      guard case .windows("free", let all, chosen: .openSea, _) = $0 else { return false }
      return all.map(\.id) == WindowID.free
        && all.filter { $0.detail != nil }.map(\.id) == [.openSea]
    }
    #expect(marked)
  }

  @Test func aTapShowsItAndOneButtonUsesIt() {
    var state = state(looking: "sea")
    let page = WindowFeature.page(.windowView, state, open)
    #expect(page.main?.id == "use")
    #expect(
      WindowFeature.tap(.tap("use"), on: .windowView, &state, open)
        == [.send(.window(.use(.openSea))), .close])
  }

  @Test func whileAppsAreLockedItSaysSoAndNothingIsSent() {
    var state = state(looking: "sea")
    for id in WindowFeature.pages {
      let page = WindowFeature.page(id, state, locked)
      #expect(page.lead?.text == "You can change yours in the morning.")
      #expect(page.main?.id == "ok" && page.parts.isEmpty && page.picture == nil)
    }
    #expect(WindowFeature.tap(.tap("use"), on: .windowView, &state, locked) == [])
  }
}
