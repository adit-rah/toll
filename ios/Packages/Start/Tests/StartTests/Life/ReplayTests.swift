import AllPages
import Diary
import Foundation
import FriendsPages
import HealthPages
import Promises
import Proof
import SavedFiles
import Synchronization
import Testing

@testable import Start

@MainActor @Suite struct ReplayTests {
  /// Someone with a diary, set up and at home.
  private func settled(hour: Int, minute: Int) async -> Someone {
    let someone = Someone(hour: 12)
    var dice = LifeDice(state: 1)
    await someone.launch()
    await someone.setUp(&dice)
    someone.wait(till: hour, minute)
    // The clock goes with whoever holds the iPhone.
    someone.diary = Diary { [unowned someone] in MainActor.assumeIsolated { someone.now } }
    await someone.launch()
    return someone
  }

  private func report(_ someone: Someone) -> String {
    someone.diary?.report(
      StateNow(
        app: "1 (1)", iOS: "26.5", up: [], off: [], standingIn: [], files: [],
        snapshot: someone.host.snapshot())) ?? ""
  }

  /// Only what the page offers, as a finger would.
  private func press(_ id: String, _ someone: Someone) async {
    #expect(someone.controls.contains(.tap(id)), "no \(id) on \(someone.pageID.rawValue)")
    await someone.tap(id)
  }

  /// Locks early, gets out, comes back an hour later and looks around.
  private func evening() async -> Someone {
    let someone = await settled(hour: 22, minute: 10)
    await press("lock-now", someone)
    someone.wait(minutes: 1)
    await press("lock", someone)
    await someone.goAway()
    someone.wait(minutes: 60)
    await someone.front()
    if let input = someone.controls.first { await someone.act(input) }
    someone.leave()
    someone.show(.settings)
    if let input = someone.controls.first { await someone.act(input) }
    someone.leave()
    return someone
  }

  @Test func aReportIsWalkedTheSameWay() async {
    let someone = await evening()
    let text = report(someone)
    let walked = await Replay(text).walk()
    #expect(walked.differs == nil, "\(text)")
    #expect(walked.report.count > 12)
    #expect(walked.someone.iPhone.isShut == someone.iPhone.isShut)
    #expect(walked.someone.status.state == someone.status.state)
    #expect(walked.someone.pageID == someone.pageID)
  }

  /// What went wrong on their iPhone and doesn't here is the first line that differs.
  @Test func whatWentAnotherWayIsNamed() async {
    let text = report(await evening())
    #expect(text.contains("send lock.lockNow: done"))
    let walked = await Replay(
      text.replacingOccurrences(of: "send lock.lockNow: done", with: "send lock.lockNow")
    ).walk()
    #expect(
      walked.differs?.hasSuffix("“send lock.lockNow”, here “send lock.lockNow: done”") == true)
  }

  /// From the first page of setup, where the answers aren't in the report.
  @Test func setupIsWalkedToo() async {
    let someone = Someone(hour: 20)
    someone.diary = Diary { [unowned someone] in MainActor.assumeIsolated { someone.now } }
    var dice = LifeDice(state: 1)
    await someone.launch()
    await someone.setUp(&dice)
    let walked = await Replay(report(someone)).walk()
    #expect(walked.someone.pageID == someone.pageID)
    #expect(walked.someone.kept.apps == someone.kept.apps)
  }
}
