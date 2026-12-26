import Foundation
import Friends
import FriendsDevice
import Keeping
import PostOffice
import Promises
import SavedFiles
import Start
import Synchronization

/// The real friends part and the post office it writes through. Each start has its own of both, behind
/// the door of that start: one that was let go still has requests on their way, and what they bring
/// back must not be written once everything is deleted.
final class FriendsOffice: Sendable {
  private let wire: HurriedWire
  /// What the person's iPhones share, and what stays on this one.
  private let keys: any Safe
  private let own: any Safe
  private let links: URL
  private let now: @Sendable () -> Date
  private let calendar: @Sendable () -> Calendar
  private let running = Mutex<Post?>(nil)

  init(
    wire: any Wire, keys: any Safe, own: any Safe, links: URL,
    now: @escaping @Sendable () -> Date = { Date() },
    calendar: @escaping @Sendable () -> Calendar = { .autoupdatingCurrent }
  ) {
    self.wire = HurriedWire(wire: wire)
    (self.keys, self.own, self.links) = (keys, own, links)
    (self.now, self.calendar) = (now, calendar)
  }

  /// Nil when the list of friends has no folder.
  func parts(kept: URL, files: any Filing, door: Door) -> FriendParts? {
    let post = post(keys: DoorSafe(safe: keys, door: door), own: DoorSafe(safe: own, door: door))
    guard let desk = FriendsDesk.onPhone(kept: kept, files: files, letters: post) else {
      return nil
    }
    running.withLock { $0 = post }
    return FriendParts(friends: HurriedFriends(part: desk), letters: post, post: post)
  }

  func letGo() { running.withLock { $0 = nil } }

  /// For "Delete everything". The door is shut by then, so it has a way of its own to what's kept, and
  /// it needn't wait for a request of the part that was let go.
  func deleteBoxes(within time: Duration) async -> [String: BoxAnswer]? {
    let post = post(keys: keys, own: own)
    return await Hurry.within(time) { await post.deleteBoxes() }?.mapValues(BoxAnswer.init)
  }

  /// At later launches. Through the post office that's in, so that closing an old box and making a new
  /// one never happen at once. One that's busy for too long is asked the next time.
  func goOnClosing(within time: Duration) async -> [String: BoxAnswer]? {
    let post = running.withLock { $0 } ?? post(keys: keys, own: own)
    let closing = Task { await Hurry.within(time) { await post.goOnClosing() } }
    // A little more than it has, so that what was heard in time still counts.
    return await soon(closing, within: time + .milliseconds(250))??.mapValues(BoxAnswer.init)
  }

  private func post(keys: any Safe, own: any Safe) -> Post {
    Post(
      wire: wire, keys: keys, kept: own, links: links, now: now, calendar: calendar,
      pause: { await Hurry.pause($0) })
  }
}

/// Takes nothing once its door is shut. Reading goes on.
private struct DoorSafe: Safe {
  let safe: any Safe
  let door: Door

  func read(_ name: String) throws -> Data? { try safe.read(name) }
  func write(_ data: Data?, to name: String) throws {
    try door.pass { try safe.write(data, to: name) }
  }
  func names(startingWith prefix: String) throws -> [String] {
    try safe.names(startingWith: prefix)
  }
}

extension BoxAnswer {
  init(_ answer: BoxClosing) {
    self =
      switch answer {
      case .closed: .closed
      case .elsewhere: .elsewhere
      case .waiting: .waiting
      case .noKeys: .noKeys
      }
  }
}
