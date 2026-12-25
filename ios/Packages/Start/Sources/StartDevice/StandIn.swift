import Promises
import StandIns
import Start

/// What the screens get for a part on the list. Nothing here is kept or sent.
enum StandIn {
  static func lock() -> any LockPart { StandInLock(People.losesTrack) }

  static func friends() -> FriendParts {
    let office = StandInPostOffice()
    return FriendParts(
      friends: StandInFriendsPart(), letters: StandInLetters(office), post: StandInPost(office))
  }
}
