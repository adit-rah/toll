import Foundation
import Promises

/// The friends part with an end to every wait for the server. What's asked waits its turn behind what
/// was asked before, so a server that says nothing would otherwise hold up everything after it. What
/// wasn't told by then stays in the list, and is told the next time.
struct HurriedFriends: FriendsPart {
  let part: any FriendsPart

  /// Someone looks at a page that waits, for a link or for "Turn off".
  static let onAPage = Duration.seconds(8)
  /// Nobody waits for a look, but a tap that comes meanwhile does.
  static let look = Duration.seconds(20)

  func friends(at now: Date) -> [Friend] { part.friends(at: now) }
  func myLook() -> WindowLook? { part.myLook() }
  func goodnight() -> Goodnight { part.goodnight() }
  func showFirst() -> ShowFirst { part.showFirst() }
  func now(at now: Date) -> FriendsNow { part.now(at: now) }
  func window(of friend: Friend, at now: Date) -> FriendWindow { part.window(of: friend, at: now) }
  func note(at now: Date) -> (from: Friend, Note)? { part.note(at: now) }

  func send(_ command: FriendCommand, at now: Date) async -> Bool {
    await Hurry.within(Self.onAPage) { await part.send(command, at: now) }
  }
  func lookAgain(at now: Date) async {
    await Hurry.within(Self.look) { await part.lookAgain(at: now) }
  }
}
