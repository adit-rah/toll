import Foundation
import Promises
import StandIns
import Testing

@testable import Friends

struct QuietMoveTests {
  @Test func someoneLeftQuietIsStillThereOnANewIPhone() async throws {
    let two = try await Pair()
    #expect(await two.ada.tap(.goQuiet(try two.ada.friend().id)))
    await two.ada.look()
    two.ada.moveToNewIPhone()
    #expect(await two.ada.tap(.begin))
    await two.ada.look()
    #expect(two.ada.now.friends.map(\.isQuiet) == [true])
  }
}
