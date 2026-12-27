import Promises
import Words

/// What the Friends widget says.
public struct FriendsWords: WordBook {
  public let name: AppName
  public init(name: AppName) { self.name = name }

  public var hangOne: Phrase { Phrase("Hang a friend’s window next to yours.") }
  /// What a friend is called when no name was typed.
  public var friend: Phrase { Phrase("Friend") }
  public func says(_ who: String) -> Phrase { Phrase("\(who) says") }
  public var goToBed: Phrase { Phrase("Go to bed.") }
  public var lockNow: Phrase { Phrase("Lock now") }

  public func there(_ hour: FriendWindow.Hour) -> Phrase {
    switch hour {
    case .morning: Phrase("Morning there")
    case .day: Phrase("Daytime there")
    case .evening: Phrase("Evening there")
    case .night: Phrase("Night there")
    }
  }

  public var lines: [Line] {
    [
      Line(hangOne, .text), Line(friend, .friend), Line(says("Sam"), .friend),
      Line(goToBed, .friend), Line(lockNow, .button),
    ] + FriendWindow.Hour.allCases.map { Line(there($0), .friend) }
  }
}
