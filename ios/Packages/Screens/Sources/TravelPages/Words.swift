import Promises
import Words

/// What the page about a new time zone says. The pictures' words are letter for letter.
public struct TravelWords: WordBook {
  public let name: AppName
  let shared: SharedWords

  public init(name: AppName) {
    self.name = name
    shared = SharedWords(name: name)
  }
  public init() { self.init(name: .current) }

  var changedZone: Phrase { "Your time zone changed.".zoned }
  func lockThere(_ time: String, in place: String) -> Phrase {
    "Apps now lock at \(time) in \(place).".zoned
  }
  var movedAndWaiting: Phrase {
    "Your times moved with you. Sleep suggestions start again in 1 week.".zoned
  }
  var moved: Phrase { "Your times moved with you.".zoned }

  public var lines: [Line] {
    [
      .init(changedZone, .headline), .init(lockThere("12:55 am", in: "Tokyo"), .headline),
      .init(movedAndWaiting, .text), .init(moved, .text), .init(shared.ok, .button),
      .init(shared.changeTheTimes, .button),
    ]
  }
}

extension String {
  fileprivate var zoned: Phrase { Phrase(self) }
}
