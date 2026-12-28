import Promises
import Testing

@testable import Messages

struct FriendNoteTapTests {
  /// Their note opens on their note, not on the list of friends.
  @Test func eachOpensOnItsOwnPage() {
    #expect(Recipe.goToBed.opens == MessagePage.goToBed.id)
    #expect(Recipe.turnIn.opens == MessagePage.turnInAsk.id)
    #expect(Recipe.gift.opens == MessagePage.givenToYou.id)
  }
}
