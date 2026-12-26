import Foundation
import Promises
import StandIns
import Start
import StartKeepers
import Testing
import TravelPages

@MainActor @Suite struct TravelKeeperTests {
  private let flew = Night(year: 2027, month: 1, day: 4)

  private func seen(after night: Night?, _ keeper: TravelKeeper, lock: LockState? = nil) -> Snapshot
  {
    var snapshot = Snapshot.standIn()
    if let lock {
      snapshot.lock = LockStatus(lock, span: nil, apps: 6, unlocksLeft: nil, version: 1)
    }
    if let night {
      snapshot.facts[.zoneChanged] = Fact(night, source: .told, asOf: snapshot.now)
    }
    keeper.fill(&snapshot)
    return snapshot
  }

  @Test func aNewClockOpensItsPageOnce() {
    let keeper = TravelKeeper(PartContext(kept: nil))
    #expect(keeper.due(in: seen(after: nil, keeper)) == nil)
    let after = seen(after: flew, keeper)
    #expect(keeper.due(in: after) == PageID("new-zone"))
    #expect(keeper.due(in: after) == nil)
  }

  @Test func nothingOpensOverTheLock() {
    let keeper = TravelKeeper(PartContext(kept: nil))
    #expect(
      keeper.due(in: seen(after: flew, keeper, lock: .locked(Locked(since: .distantPast)))) == nil)
    #expect(keeper.due(in: seen(after: flew, keeper)) == PageID("new-zone"))
  }

  @Test func whatTheyWereToldIsNotSaidAgain() async throws {
    let keeper = TravelKeeper(PartContext(kept: nil))
    let said = ZoneSaid(night: flew, zone: Snapshot.standIn().calendar.timeZone.identifier)
    let command = try OwnCommand("zoneSaid", said)
    #expect(await keeper.carryOut(.own(command), at: .now) == .done)
    #expect(keeper.due(in: seen(after: flew, keeper)) == nil)
    await keeper.forget()
    #expect(keeper.due(in: seen(after: flew, keeper)) == PageID("new-zone"))
  }
}
