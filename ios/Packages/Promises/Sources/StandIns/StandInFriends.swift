import Foundation
import Promises
import Synchronization

public enum StandInFriends {
  private static let zones = [
    "America/Toronto", "Europe/London", "Asia/Kolkata", "America/Vancouver", "Asia/Tokyo",
    "Australia/Sydney",
  ]
  private static let windows: [WindowID] = [.openSea, .plainSky, .rooftops]

  public static func some(_ count: Int) -> [Friend] {
    (0..<count).map { n in
      Friend(
        id: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, UInt8(n + 1))),
        name: "Friend \(n + 1)",
        look: .init(
          window: windows[n % 3], shape: WindowLook.Shape.allCases[n % 4],
          frame: WindowLook.Frame.allCases[n % 6]),
        timeZone: zones[n % zones.count], since: Night(year: 2026, month: 12, day: 1))
    }
  }
}

/// Friends who never write by themselves.
public final class StandInFriendsPart: FriendsPart {
  private struct Kept {
    var friends: [Friend]
    var look: WindowLook? = .init(window: .rooftops, shape: .panes, frame: .white)
    var goodnight = Goodnight.whenITap
    var first = ShowFirst.mostInTouch
    var sent: [FriendCommand] = []
    var newLink: InviteAnswer?
    var joining: FriendsNow.Joining?
    var invited: [FriendsNow.Invited] = []
  }
  private let kept: Mutex<Kept>
  public init(_ friends: [Friend] = StandInFriends.some(4)) {
    kept = Mutex(Kept(friends: friends))
  }

  /// What was asked for, in order, so a test can look.
  public var sent: [FriendCommand] { kept.withLock { $0.sent } }

  public func friends(at now: Date) -> [Friend] { kept.withLock { $0.friends } }
  public func myLook() -> WindowLook? { kept.withLock { $0.look } }
  public func goodnight() -> Goodnight { kept.withLock { $0.goodnight } }
  public func showFirst() -> ShowFirst { kept.withLock { $0.first } }
  public func note(at now: Date) -> (from: Friend, Note)? { nil }
  public func lookAgain(at now: Date) async {}
  public func now(at now: Date) -> FriendsNow {
    let kept = kept.withLock { $0 }
    let windows = kept.friends.map { ($0.id, window(of: $0, at: now)) }
    return FriendsNow(
      place: kept.look == nil ? .off : .here, friends: kept.friends,
      windows: Dictionary(uniqueKeysWithValues: windows), invited: kept.invited,
      newLink: kept.newLink, joining: kept.joining,
      isFull: kept.friends.count + kept.invited.count >= 20,
      settings: FriendSettings(
        look: kept.look, goodnight: kept.goodnight, showFirst: kept.first))
  }

  public func window(of friend: Friend, at now: Date) -> FriendWindow {
    var there = Calendar(identifier: .gregorian)
    there.timeZone = friend.timeZone.flatMap(TimeZone.init(identifier:)) ?? .gmt
    let hour: FriendWindow.Hour =
      switch there.component(.hour, from: now) {
      case 0..<6: .night
      case 6..<11: .morning
      case 11..<18: .day
      default: .evening
      }
    let said = friend.saidGoodnight == Night(containing: now, in: there)
    let shown: FriendWindow.Hour = hour == .evening && said ? .night : hour
    return FriendWindow(look: friend.look, hour: shown, lightIsOn: shown != .night)
  }

  public func send(_ command: FriendCommand, at now: Date) async -> Bool {
    kept.withLock { kept in
      kept.sent.append(command)
      switch command {
      case .setLook(let look): kept.look = look
      case .invite(let name): invite(name, &kept)
      case .endInvitation(let id): kept.invited.removeAll { $0.id == id }
      case .openLink(let link):
        kept.joining = .window(
          link,
          FriendWindow(
            look: .init(window: .openSea, shape: .arch, frame: .wood), hour: .evening,
            lightIsOn: true))
      case .doneWithLink:
        kept.newLink = nil
        kept.joining = nil
      case .acceptInvitation(_, let name, let look):
        kept.look = look
        kept.joining = nil
        kept.friends += StandInFriends.some(kept.friends.count + 1).suffix(1).map {
          var friend = $0
          friend.name = name
          return friend
        }
      case .sayGoodnight(let how): kept.goodnight = how
      case .showFirst(let order): kept.first = order
      case .pin(let id, let on):
        for n in kept.friends.indices where kept.friends[n].id == id { kept.friends[n].pinned = on }
      case .nameThem(let id, let name):
        for n in kept.friends.indices where kept.friends[n].id == id { kept.friends[n].name = name }
      case .goQuiet(let id), .hearAgain(let id):
        for n in kept.friends.indices where kept.friends[n].id == id {
          kept.friends[n].isQuiet = command == .goQuiet(id)
        }
      case .takeDown(let id): kept.friends.removeAll { $0.id == id }
      case .turnOff:
        kept.friends = []
        kept.look = nil
      default: break
      }
    }
    return true
  }

  private func invite(_ name: String, _ kept: inout Kept) {
    guard kept.friends.count + kept.invited.count < 20 else {
      kept.newLink = .full
      return
    }
    let number = kept.sent.count
    guard let link = URL(string: "https://example.com/w/roofs#made-up-\(number)") else { return }
    kept.newLink = .link(link)
    kept.invited.append(.init(id: "\(number)", name: name, link: link, hasEnded: false))
  }
}
