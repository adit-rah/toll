import Foundation
import Promises
import Words

/// What the invitation pages say. A name in a sentence is one this person typed, and it stays here:
/// nothing that is sent carries one.
public struct InviteWords: WordBook {
  public let name: AppName
  public let shared: SharedWords
  public init(name: AppName) {
    self.name = name
    shared = SharedWords(name: name)
  }
  public init() { self.init(name: .current) }

  // Before the first friend.
  var hangNext: Phrase {
    "Hang your window next to a friend’s. You’ll see theirs, and you can say\u{a0}goodnight.".phrase
  }
  var invite: Phrase { "Invite a friend".phrase }
  var changeWindow: Phrase { "Change your window".phrase }
  var inviteShort: Phrase { "Invite".phrase }
  /// What a friend is called when no name was typed.
  var aFriend: Phrase { "Friend".phrase }

  /// For the Friends tab when something of theirs is waiting for the internet.
  public var offline: Phrase {
    "No internet. Windows still follow the clock, and your notes will go when you’re\u{a0}back."
      .phrase
  }
  var eveningThere: Phrase { "Evening there".phrase }
  var nightThere: Phrase { "Night there".phrase }
  var dayThere: Phrase { "Daytime there".phrase }
  var morningThere: Phrase { "Morning there".phrase }

  // Where Friends is.
  var cantRead: Phrase { "Your friends can’t be read just now.".phrase }
  var stillLooking: Phrase {
    "Still looking for your friends. A new iPhone can take a while to get them from iCloud.".phrase
  }
  var tryAgain: Phrase { "Try again".phrase }
  var startFresh: Phrase { "Start fresh".phrase }
  /// Someone new has no friends for iCloud to bring, so nothing comes until they say so.
  var newHere: Phrase {
    "New to Friends? Start fresh. Anyone you had before will need to be added again.".phrase
  }
  var goesWhenReady: Phrase {
    "Your window goes up on theirs once Friends is ready on this iPhone.".phrase
  }
  var onOtherPhone: Phrase { "Friends is on your other iPhone.".phrase }
  var useHere: Phrase { "Use Friends on this iPhone?".phrase }
  var otherStops: Phrase {
    "The other one will stop, and links you haven’t had an answer to will stop working.".phrase
  }
  var useIt: Phrase { "Use it here".phrase }
  var notReady: Phrase {
    "Friends isn’t ready yet. Try again in a moment.".phrase
  }

  // Inviting.
  var getALink: Phrase { "They get a link with a picture of your\u{a0}window.".phrase }
  var cardTitle: Phrase { "A friend hung a window for you".phrase }
  var cardDetail: Phrase { "Hang yours next to it".phrase }
  var theirName: Phrase { "Their name".phrase }
  var whatTheySee: Phrase {
    "A friend sees your window, whether it’s day or night for you, and the notes you send. Nothing about your sleep, your apps or where you\u{a0}are."
      .phrase
  }
  var makeLink: Phrase { "Make the link".phrase }
  var chooseWho: Phrase { "Choose who to send it to".phrase }
  func linkFor(_ person: String) -> Phrase { "The link for \(person) is ready.".phrase }
  var byDay: Phrase {
    "It’s between midnight and 5 am. You can invite them later.".phrase
  }
  var tryOnline: Phrase { "No internet. Try again when you’re\u{a0}back.".phrase }
  var phoneFull: Phrase { "This iPhone is full, so nothing was saved.".phrase }

  // Answering a link.
  var hangNextToTheirs: Phrase { "Hang your window next to\u{a0}theirs?".phrase }
  var eachOther: Phrase {
    "You’ll see each other’s window, and you can send each other short\u{a0}notes.".phrase
  }
  var theyWontSee: Phrase {
    "They won’t see your sleep, your apps or where you\u{a0}are. Nobody is told if you say\u{a0}no."
      .phrase
  }
  var hangMine: Phrase { "Hang mine".phrase }
  var goesAfterNoon: Phrase {
    "Nothing goes out between midnight and 5 am. Yours will go up on theirs after noon.".phrase
  }
  var ownLink: Phrase { "You made this link.".phrase }
  var sendIt: Phrase { "Send it to your friend.".phrase }
  var alreadyUp: Phrase { "Your windows are already up.".phrase }
  var deadLink: Phrase { "This link doesn’t open a window.".phrase }
  var tapTheLink: Phrase { "Tap the link again.".phrase }
  var seeFriends: Phrase { "See your friends".phrase }

  // Once it's hung.
  func hungAWindow(_ person: String) -> Phrase { "\(person) hung a window.".phrase }
  var oneMore: Phrase { "For your first friend, you each get to keep one more\u{a0}window.".phrase }
  var chooseAWindow: Phrase { "Choose a window".phrase }
  var later: Phrase { "Later".phrase }

  // Their own window.
  var yourWindow: Phrase { shared.yourWindow }
  var howTheySee: Phrase { "This is how friends see\u{a0}it.".phrase }
  var plain: Phrase { "Plain".phrase }
  var panes: Phrase { "Four panes".phrase }
  var arch: Phrase { "Arch".phrase }
  var round: Phrase { "Round".phrase }
  var night: Phrase { "Night blue".phrase }
  var white: Phrase { "White".phrase }
  var wood: Phrase { "Wood".phrase }
  var blue: Phrase { "Blue".phrase }
  var red: Phrase { "Red".phrase }
  var green: Phrase { "Green".phrase }

  // Sharing it.
  var shareTitle: Phrase { "Share your window".phrase }
  var picture: Phrase { "Picture".phrase }
  var film: Phrase { "6-second film".phrase }
  var nothingAbout: Phrase { "No times, no names, nothing about your\u{a0}sleep.".phrase }
  var shareIt: Phrase { "Share it".phrase }

  /// Every page here, once apps are locked.
  var forTheMorning: Phrase { "This can wait for the morning.".phrase }

  var twenty: Phrase { "You have 20 windows\u{a0}up.".phrase }
  var takeOneDown: Phrase {
    "That’s as many as \(name) holds. Take one down to hang\u{a0}another.".phrase
  }

  public var lines: [Line] {
    let person = "Maximiliana"
    let headlines = [
      invite, useHere, hangNextToTheirs, ownLink, alreadyUp, deadLink, hungAWindow(person),
      yourWindow, shareTitle, twenty,
    ]
    let buttons = [
      invite, changeWindow, inviteShort, tryAgain, startFresh, useIt, makeLink, chooseWho, hangMine,
      seeFriends, chooseAWindow, later, shareIt, picture, film, plain, panes, arch, round,
    ]
    let labels = [aFriend, theirName, night, white, wood, blue, red, green]
    let friend = [
      cardTitle, cardDetail, eveningThere, nightThere, dayThere, morningThere, onOtherPhone,
    ]
    let text = [
      hangNext, offline, cantRead, stillLooking, otherStops, notReady, getALink,
      whatTheySee, linkFor(person), byDay, tryOnline, phoneFull, eachOther, theyWontSee,
      goesAfterNoon, sendIt, tapTheLink, forTheMorning, newHere, goesWhenReady, oneMore, howTheySee,
      nothingAbout,
      takeOneDown,
    ]
    return headlines.map { Line($0, .headline) } + buttons.map { Line($0, .button) }
      + labels.map { Line($0, .label) } + friend.map { Line($0, .friend) }
      + text.map { Line($0, .text) }
  }
}

extension String {
  fileprivate var phrase: Phrase { Phrase(self) }
}
