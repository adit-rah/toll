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
  public func invite(_ name: String, at now: Date) async -> InviteAnswer {
    guard friends(at: now).count < 20 else { return .full }
    return URL(string: "https://example.com/w/roofs#made-up").map { .link($0) } ?? .offline
  }
  public func now(at now: Date) -> FriendsNow {
    let friends = friends(at: now)
    return FriendsNow(
      place: myLook() == nil ? .off : .here, friends: friends,
      windows: Dictionary(uniqueKeysWithValues: friends.map { ($0.id, window(of: $0, at: now)) }),
      isFull: friends.count >= 20,
      settings: FriendSettings(look: myLook(), goodnight: goodnight(), showFirst: showFirst()))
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
}
