import Foundation
import InvitePages
import Promises
import Words

/// What someone calls a friend, or "Friend" until they've typed a name. In a sentence that's "your
/// friend". It's never sent.
struct Called: Sendable, Equatable {
  let isUnnamed: Bool
  /// By itself, as under a window.
  let alone: String
  let first: String
  let inside: String

  init(_ name: String) {
    let nobody = InviteWords().aFriend.text
    isUnnamed = name.isEmpty || name == nobody
    alone = isUnnamed ? nobody : name
    first = isUnnamed ? "Your friend" : name
    inside = isUnnamed ? "your friend" : name
  }
}

/// What the Friends pages say. A sentence about a friend is what they sent, the clock where they are,
/// or what this person did.
public struct FriendWords: WordBook {
  public let name: AppName
  public let shared: SharedWords
  public init(name: AppName) {
    self.name = name
    shared = SharedWords(name: name)
  }
  public init() { self.init(name: .current) }

  // The list.
  var invite: Phrase { "Invite".phrase }
  var whileYouSlept: Phrase { "While you slept".phrase }
  var theirNotes: Phrase { "Notes".phrase }
  func alone(_ who: Called) -> Phrase { who.alone.phrase }
  func morningTo(_ who: Called) -> Phrase { "Say good morning to \(who.inside)".phrase }
  func morningTo(count: Int) -> Phrase {
    (count == 2 ? "Say good morning to both" : "Say good morning to all \(count)").phrase
  }
  var links: Phrase { "Links you’ve sent".phrase }
  var linkWaits: Phrase { "Tap to send it again".phrase }
  var linkEnded: Phrase { "This link has ended".phrase }
  func notesAgain(_ time: String) -> Phrase { "You can send notes again at \(time).".phrase }
  var forTheMorning: Phrase { "This can wait for the morning.".phrase }
  var notHere: Phrase { "This window isn’t up any more.".phrase }
  var phoneFull: Phrase { "This iPhone is full, so nothing was saved.".phrase }

  func there(_ hour: FriendWindow.Hour) -> Phrase {
    switch hour {
    case .morning: "Morning there".phrase
    case .day: "Daytime there".phrase
    case .evening: "Evening there".phrase
    case .night: "Night there".phrase
    }
  }
  func itIs(_ hour: FriendWindow.Hour) -> Phrase {
    switch hour {
    case .morning: "It’s morning there.".phrase
    case .day: "It’s daytime there.".phrase
    case .evening: "It’s evening there.".phrase
    case .night: "It’s night there.".phrase
    }
  }

  // After the list was lost.
  var keepThis: Phrase { "Keep this window?".phrase }
  var listLost: Phrase {
    "\(name) lost your list, and the windows came back without names. Notes start again when you’ve looked at each one."
      .phrase
  }
  func toLookAt(_ count: Int) -> Phrase {
    "\(Format.count(count, "window")) to look at. Nobody is told what you choose.".phrase
  }
  var theirName: Phrase { "Their name".phrase }
  var keepIt: Phrase { "Keep it".phrase }
  var takeItDown: Phrase { "Take it down".phrase }

  // Someone who answered a link and may have been taken down.
  var hangThis: Phrase { "Hang this window?".phrase }
  func wasDown(_ who: Called) -> Phrase {
    "Someone answered the link you made for \(who.inside). You took their window down before."
      .phrase
  }
  func mayHaveBeenDown(_ who: Called) -> Phrase {
    "Someone answered the link you made for \(who.inside). This iPhone can’t tell if you took their window down before."
      .phrase
  }
  var nobodyIsTold: Phrase { "Nobody is told if you say no.".phrase }
  var hangIt: Phrase { "Hang it".phrase }

  // One friend.
  var sayGoodnight: Phrase { "Say goodnight".phrase }
  var goodnightEveryone: Phrase { "Say goodnight to everyone".phrase }
  var saidGoodnight: Phrase { "Said goodnight".phrase }
  var sayGoodMorning: Phrase { "Say good morning".phrase }
  var tellThem: Phrase { "Tell them to go to bed".phrase }
  func more(_ who: Called) -> Phrase { "More for \(who.inside)".phrase }
  var quietNow: Phrase {
    "You’ve gone quiet. No notes pass between you, and your window follows the clock.".phrase
  }
  var hearAgain: Phrase { "Let notes pass again".phrase }
  func theyWrote(_ note: Note) -> Phrase { "They wrote: \(text(of: note).text)".phrase }

  func sentTo(_ who: Called) -> Phrase { "Sent to \(who.inside).".phrase }
  func onItsWay(_ who: Called) -> Phrase { "On its way to \(who.inside).".phrase }
  var neverTold: Phrase { "Nobody is ever told when a note was opened.".phrase }
  var notSent: Phrase { "This wasn’t sent.".phrase }

  var sendANote: Phrase { "Send a note".phrase }
  var turnInTogether: Phrase { "Turn in together".phrase }
  var lendAWindow: Phrase { "Lend a window".phrase }
  var giveAWindow: Phrase { "Give a window".phrase }
  func settings(for who: Called) -> Phrase { "Settings for \(who.inside)".phrase }

  func text(of note: Note) -> Phrase {
    switch note {
    case .goodnight: "Goodnight".phrase
    case .goToBed: "Go to bed.".phrase
    case .goodMorning: "Good morning".phrase
    case .bigDay: "Big day tomorrow. Sleep well.".phrase
    case .sleepIn: "Sleep in. You earned it.".phrase
    case .talkTomorrow: "Talk tomorrow".phrase
    }
  }
}

extension String {
  var phrase: Phrase { Phrase(self) }
}
