import Foundation
import Promises
import StandIns
import Testing

@testable import Friends

struct TakeDownMoveTests {
  @Test func aTakeDownThatHasNotGoneStillGoesFromANewIPhone() async throws {
    let two = try await Pair()
    await two.office.goDown()
    let box = try #require(two.ada.circle.people.first?.box)
    #expect(await two.ada.tap(.takeDown(try two.ada.friend().id)))
    // What waits on the old iPhone stays on it.
    try await two.ada.letters.dropWaiting(to: box)
    two.ada.moveToNewIPhone()
    await two.office.goDown(false)
    #expect(await two.ada.tap(.begin))
    await two.ada.look()
    two.clock.now = at(11, 19)
    await two.sam.look()
    two.clock.now = at(12, 13)
    #expect(two.sam.now.friends.isEmpty)
  }
}
