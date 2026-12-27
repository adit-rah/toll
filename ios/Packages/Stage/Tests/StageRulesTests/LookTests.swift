import Foundation
import Promises
import StageRules
import StandIns
import Testing

@Suite struct LookTests {
  @Test func onlyALockTimeWithNoLockIsAskedAbout() throws {
    let command = try OwnCommand("app", "tryAgain")
    let due = Snapshot.standIn(People.losesTrack, at: TimeOfDay(23, 30), state: .due)
    #expect(Look.again(due) == .send(.own(command)))
    let open = Snapshot.standIn(People.losesTrack, at: TimeOfDay(18, 20), state: .open)
    #expect(Look.again(open) == nil)
  }
}
