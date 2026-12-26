import Foundation
import PostOffice
import Promises
import Start

/// Friends in an app with no post office. The pages say so. Nothing is taken, kept or sent, so there's
/// nothing waiting on the day there is one.
struct NoFriendsYet: FriendsPart {
  static var parts: FriendParts {
    let post = Post(
      wire: NoWire(), keys: NothingSafe(), kept: NothingSafe(), links: URL(filePath: "/"))
    return FriendParts(friends: NoFriendsYet(), letters: post, post: post)
  }

  func friends(at now: Date) -> [Friend] { [] }
  func myLook() -> WindowLook? { nil }
  func goodnight() -> Goodnight { .never }
  func showFirst() -> ShowFirst { .mostInTouch }
  func now(at now: Date) -> FriendsNow { FriendsNow(place: .unreachable, mayWrite: false) }
  func window(of friend: Friend, at now: Date) -> FriendWindow {
    FriendWindow(look: friend.look, hour: .night, lightIsOn: false)
  }
  func note(at now: Date) -> (from: Friend, Note)? { nil }
  func send(_ command: FriendCommand, at now: Date) async -> Bool { false }
  func lookAgain(at now: Date) async {}
}

private struct NoWire: Wire {
  struct Nowhere: Error {}
  func post(_ path: String, body: Data, signature: String?) async throws -> Answer {
    throw Nowhere()
  }
}

/// Holds nothing and takes nothing, so the post office never has a box to act for.
private struct NothingSafe: Safe {
  struct Full: Error {}
  func read(_ name: String) throws -> Data? { nil }
  func write(_ data: Data?, to name: String) throws { if data != nil { throw Full() } }
  func names(startingWith prefix: String) throws -> [String] { [] }
}
