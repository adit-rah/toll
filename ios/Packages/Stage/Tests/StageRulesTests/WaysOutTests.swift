import Foundation
import Pages
import Promises
import Testing

@testable import StageRules

@MainActor @Suite struct WaysOutTests {
  let urgent = PageStep.send(.lock(.unlock(.urgent)))

  @Test func appsAreOpenedFirstWhenTheLockAnswers() async {
    var done: [PageStep] = []
    let steps = [urgent, .call("911")]
    for index in steps.indices {
      _ = await WaysOut.carryOut(steps, at: index, patience: 60) { step in
        if step == urgent { try? await Task.sleep(for: .milliseconds(20)) }
        done.append(step)
        return nil
      }
    }
    #expect(done == steps)
  }

  @Test func aLockThatNeverAnswersDoesntHoldUpACall() async {
    var done: [PageStep] = []
    var stuck: CheckedContinuation<Void, Never>?
    let steps = [urgent, .call("911")]
    for index in steps.indices {
      _ = await WaysOut.carryOut(steps, at: index, patience: 0.01) { step in
        if step == urgent { await withCheckedContinuation { stuck = $0 } }
        done.append(step)
        return nil
      }
    }
    #expect(done == [.call("911")])
    stuck?.resume()
  }

  /// Any other step is waited for, and its answer still reaches the page.
  @Test func nothingElseIsHurried() async {
    let steps: [PageStep] = [.ask(.chooseContact), .go(.tonight)]
    let answer = await WaysOut.carryOut(steps, at: 0, patience: 0) { _ in
      try? await Task.sleep(for: .milliseconds(20))
      return .answered(.chooseContact, true)
    }
    #expect(answer == .answered(.chooseContact, true))
  }
}
