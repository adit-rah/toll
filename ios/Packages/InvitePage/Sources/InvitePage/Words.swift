import Foundation
import Promises
import Words

/// What the page says. No name of anyone: the link carries none.
public struct InvitePageWords: WordBook {
  public let name: AppName
  public init(name: AppName) { self.name = name }
  public init() { self.init(name: .current) }

  var title: Phrase { "A friend hung a window for\u{a0}you.".phrase }
  var lead: Phrase {
    "Hang yours next to it. You’ll see each other’s light go out at\u{a0}night.".phrase
  }
  var about: Phrase {
    "\(name) helps you put your phone down and sleep well. It’s\u{a0}free.".phrase
  }
  var get: Phrase { "Get \(name)".phrase }
  var haveIt: Phrase { "I already have it".phrase }
  /// A page with no script can't hand the link on, so the person taps it again.
  var tapAgain: Phrase { "Go back and tap the link again.".phrase }
  /// The card a message shows for the link.
  var cardTitle: Phrase { "A friend hung a window for you".phrase }
  var cardDetail: Phrase { "Hang yours next to it".phrase }

  public var lines: [Line] {
    [
      Line(title, .headline), Line(lead, .text), Line(about, .text), Line(get, .button),
      Line(haveIt, .button), Line(tapAgain, .text), Line(cardTitle, .friend),
      Line(cardDetail, .friend),
    ]
  }
}

extension String {
  fileprivate var phrase: Phrase { Phrase(self) }
}
