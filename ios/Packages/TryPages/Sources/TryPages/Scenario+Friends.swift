import Foundation
import Promises

extension Scenario {
  public enum FriendsState: String, CaseIterable, Sendable {
    case offline, joining, hung, elsewhere, looking
    /// An app with no post office.
    case unreachable
    /// Notes from two friends, "Go to bed", someone who asks to turn in, and a window lent and given.
    case busy
    /// Both said yes, and the time has come.
    case agreed
    /// The list broke, and everyone is looked at again.
    case lost
    /// Four friends with names, each with their own window.
    case named

    func stand(_ now: inout FriendsNow, at time: Date) {
      let friends = now.friends.map(\.id)
      switch self {
      // They're who `StandInApp` begins with, and the second of them has said goodnight.
      case .named:
        if friends.count > 1 { now.notes = [friends[1]: .goodnight] }
      case .offline: now.isOffline = true
      case .elsewhere: now.place = .elsewhere
      case .unreachable: now = FriendsNow(place: .unreachable, mayWrite: false)
      case .looking:
        now.place = .looking
        now.friends = []
      case .joining:
        guard let link = URL(string: "https://example.com/sea/arch/wood#made-up") else { return }
        now.joining = .window(
          link,
          FriendWindow(
            look: .init(window: .openSea, shape: .arch, frame: .wood), hour: .evening,
            lightIsOn: true))
      case .hung:
        now.justHung = friends.first.map { [$0] } ?? []
        now.mayChooseWindow = true
      case .busy:
        guard friends.count > 1 else { return }
        now.notes = [friends[0]: .goodnight, friends[1]: .talkTomorrow]
        now.goToBed = [friends[0]]
        now.turnIns = [
          .init(friend: friends[1], at: time.addingTimeInterval(1800), stage: .theyAsk)
        ]
        now.lent = .init(id: "lent", friend: friends[0], window: .openSea)
        now.gifts = [.init(id: "gift", friend: friends[1], window: .openSea, receipt: Data([1]))]
      case .agreed:
        guard let friend = friends.first else { return }
        now.turnIns = [.init(friend: friend, at: time.addingTimeInterval(-60), stage: .agreed)]
      case .lost:
        now.toCheck = now.friends.map {
          var friend = $0
          friend.name = ""
          return friend
        }
        now.friends = []
        now.listWasLost = true
      }
    }
  }
}
