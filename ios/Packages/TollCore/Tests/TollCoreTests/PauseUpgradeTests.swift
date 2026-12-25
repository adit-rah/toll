import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// Schema 8 to 9 (D136): the shared pool becomes the night's, and a pause under way at the upgrade
/// ends as it was started, lifting every block until its time.
struct PauseUpgradeTests {
  func upgraded(_ edit: (inout [String: Any]) -> Void = { _ in }) throws -> DuskState {
    var object = try #require(
      try JSONSerialization.jsonObject(with: StateFixtureTests.fixture("v8")) as? [String: Any])
    edit(&object)
    return DuskStore.decode(try JSONSerialization.data(withJSONObject: object))
  }

  @Test func theSharedPoolBecomesTheNights() throws {
    let state = try upgraded { object in
      object["unlocks"] = ["spent": 2, "used": 5, "week": "2026-11-16T00:00:00Z"]
    }
    #expect(state.schema == DuskState.schema)
    #expect(state.nightSupply.spent == 2)
    #expect(state.nightSupply.used == 5)
    #expect(state.supplies[BlockID("study")] == nil)
    #expect(state.blocks.allSatisfy { $0.pauses == Block.Pauses() })
    #expect(
      state.pausesLeft(
        try #require(state.sleepBlock), now: date(2026, 11, 17, 23), calendar: london,
        config: .defaults) == 1)
    // Nothing yet that an older build would lose: it may still write the file.
    #expect(state.reader < DuskState.schema)
  }

  /// The fixture's pause opened at 11:01 pm for 10 minutes, before blocks had their own: it lifts
  /// every block, the night and Late, until 11:11, then both come back and its schedule stops.
  @Test func aPauseOpenAtTheUpgradeEndsOnTime() throws {
    var state = try upgraded()
    state.blocks.append(
      Block(
        id: BlockID("late"), name: "Late", kind: .other, place: nil,
        schedule: .everyDay(TimeWindow(start: time(22), end: time(23, 30))), apps: Data([3])))
    state.pending = [:]
    #expect(state.door?.block == nil)
    let during = run(&state, date(2026, 11, 17, 23, 5))
    #expect(state.isPaused(BlockID("sleep")) && state.isPaused(BlockID("late")))
    #expect(during.shield.isOff)
    let after = run(&state, date(2026, 11, 17, 23, 11), .doorEnd)
    #expect(state.door == nil)
    #expect(after.door == .stop)
    #expect(after.shield.selections == [Data([1]), Data([3])])
  }

  /// Lock again within the regret time gives that pause back to the night, where it was spent.
  @Test func lockAgainOnAnOldPauseReturnsItToTheNight() throws {
    var state = try upgraded { object in
      object["unlocks"] = ["spent": 1, "used": 1, "week": "2026-11-16T00:00:00Z"]
    }
    #expect(apply(.lockDoor, &state, date(2026, 11, 17, 23, 2)) == nil)
    #expect(state.nightSupply.spent == 0)
    #expect(state.door == nil)
  }
}
