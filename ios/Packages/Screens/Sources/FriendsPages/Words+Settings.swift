import Promises
import Words

extension FriendWords {
  var whenITap: Phrase { "When I tap it".phrase }
  var byItself: Phrase { "By itself, at an hour I choose".phrase }
  var never: Phrase { "Never".phrase }
  var lightGoesOut: Phrase { "Your light goes out at".phrase }
  var whenLightOut: Phrase { "When does your light go out?".phrase }
  var friendSeesChange: Phrase { "Your friend sees the change within a day.".phrase }
  var theyCanTellMe: Phrase { "Friends can tell me to go to bed".phrase }
  var showDayOrNight: Phrase { "Show if it’s day or night for me".phrase }
  var whoShowsFirst: Phrase { "Who shows first".phrase }
  var turnOffRow: Phrase { "Turn Friends off".phrase }

  var everyNight: Phrase {
    "Friends see your light go out at this hour every night, whatever you do. It isn’t your lock time."
      .phrase
  }
  var hour: Phrase { "The hour your light goes out".phrase }

  var mostInTouch: Phrase { "Most in touch".phrase }
  var swappedLately: Phrase { "Friends you’ve swapped notes with lately".phrase }
  var myOwnOrder: Phrase { "My own order".phrase }
  var dragThem: Phrase { "Drag them into place".phrase }
  var alwaysInWidget: Phrase { "Always in the widget".phrase }
  var onlyYouSee: Phrase {
    "Only you see this. Everyone else takes turns in the widget.".phrase
  }

  var nameRow: Phrase { "Name".phrase }
  var nameStays: Phrase {
    "Only you see this name. It stays on this iPhone.".phrase
  }
  func canTellMe(_ who: Called) -> Phrase {
    "\(who.first) can tell me to go to bed".phrase
  }
  func stopWith(_ who: Called) -> Phrase { "Stop with \(who.inside)".phrase }
  func stopWithQuestion(_ who: Called) -> Phrase { "Stop with \(who.inside)?".phrase }
  func noMoreNotes(_ who: Called) -> Phrase {
    "No more notes pass between you. \(name) doesn’t tell \(who.inside) either way.".phrase
  }
  var linksEnd: Phrase {
    "Links you’ve sent and haven’t had an answer to stop working too.".phrase
  }
  var staySafe: Phrase { "Get help staying safe".phrase }
  var goQuiet: Phrase { "Go quiet".phrase }
  func stillSees(_ who: Called) -> Phrase {
    "\(who.first) still sees your window, by the clock".phrase
  }
  var takeBothDown: Phrase { "Take both windows down".phrase }
  func mayNotice(_ who: Called) -> Phrase {
    "\(who.first) may notice that yours is gone".phrase
  }

  var inDanger: Phrase { "If you’re in danger now, call 9-1-1.".phrase }
  var callEmergency: Phrase { Phrase("Call 9-1-1", spoken: "Call 9 1 1") }
  var inTheUS: Phrase { "In the US".phrase }
  var usLine: Phrase {
    "Call 1-800-799-7233, or text START to 88788. Any hour".phrase
  }
  var textInstead: Phrase { "Text instead".phrase }
  var inCanada: Phrase { "In Canada".phrase }
  var canadaLine: Phrase { "Find the line for your province at sheltersafe.ca".phrase }
  var noRecord: Phrase {
    "\(name) keeps no record of this page. Your iPhone still lists calls, texts and websites."
      .phrase
  }

  var turnOffQuestion: Phrase { "Turn Friends off?".phrase }
  var allErased: Phrase {
    "Your friends’ windows and notes are erased here and on our server. Friends aren’t told.".phrase
  }
  var windowsGiven: Phrase { "Windows you were given stay yours.".phrase }
  var onlyThisPhone: Phrase {
    "This erases Friends on this iPhone only. Turn it off on your other iPhone too.".phrase
  }
  var keepFriends: Phrase { "Keep Friends".phrase }

  /// Every sentence, in every form it takes.
  public var lines: [Line] {
    let people = [Called("Maximiliana"), Called("")]
    let time = "12:05\u{a0}am"
    let lake = shared.mountainLake
    let headlines =
      people.flatMap {
        [
          sentTo($0), onItsWay($0), more($0), saysGoToBed($0), turningIn($0), turnInWith($0, time),
          lend($0), give($0), lentYou($0, lake), lentYou($0, nil), gaveYou($0, lake),
          gaveYou($0, nil), stopWithQuestion($0), alone($0),
        ]
      } + [
        keepThis, hangThis, notSent, turnInTogether, goodnight, turnOffQuestion, staySafe,
        whoShowsFirst, lightGoesOut, whenLightOut, friendSeesChange,
      ]
    let buttons =
      people.flatMap { [morningTo($0), more($0), goodnightTo($0), ask($0)] } + [
        invite, morningTo(count: 2), morningTo(count: 20), keepIt, takeItDown, hangIt, sayGoodnight,
        sayGoodMorning, tellThem, hearAgain, notYet, toEveryone, undo, tapToClose, useMyUsual,
        askAgain, lockAt(time), lend(window: lake), hangItTonight, keepMine, saveForLater,
        keepFriends, turnOffRow, callEmergency, goodnightEveryone,
      ]
    let friend =
      people.flatMap { [stillSees($0), mayNotice($0), isntTold($0), saidNotTonight($0)] }
      + [FriendWindow.Hour.morning, .day, .evening, .night].flatMap { [there($0), itIs($0)] }
      + Note.allCases.map { theyWrote($0) }
    let labels =
      people.flatMap { [settings(for: $0), stopWith($0), canTellMe($0)] }
      + [OwnWindow.From.bought, .nights, .firstFriend, .gift].map { from($0) }
      + Note.allCases.map { text(of: $0) } + [
        whileYouSlept, theirNotes, links, linkWaits, linkEnded, theirName, sendANote,
        turnInTogether, lendAWindow, giveAWindow, usualTime, whenITap, byItself, never,
        lightGoesOut, theyCanTellMe, showDayOrNight, whoShowsFirst, turnOffRow, hour, mostInTouch,
        swappedLately, myOwnOrder, dragThem, alwaysInWidget, nameRow, goQuiet, takeBothDown,
        inTheUS, textInstead, inCanada, saidGoodnight,
      ]
    return headlines.map { Line($0, .headline) } + buttons.map { Line($0, .button) }
      + friend.map { Line($0, .friend) } + labels.map { Line($0, .label) }
      + (texts(people, time) + safety).map { Line($0, .text) }
  }

  private var safety: [Phrase] { [inDanger, usLine, canadaLine, noRecord] }

  private func texts(_ people: [Called], _ time: String) -> [Phrase] {
    people.flatMap {
      [
        wasDown($0), mayHaveBeenDown($0), sameMoment($0), yoursLock($0), youAsked($0, time),
        bothSaidYes($0, time), youAnd($0, time), asksToTurnIn($0, time), noMoreNotes($0),
      ]
    } + [
      notesAgain(time), forTheMorning, notHere, phoneFull, listLost, toLookAt(1),
      toLookAt(20), nobodyIsTold, quietNow, neverTold, wouldLockUntil(time), cantLock,
      alreadyLocked, nobodySaysSo, arentLocked, lockedUntil(time), youLockAt(time), nothingLocks,
      wouldLockThen, lockAnyway(time), tooEarly, nobodyAsks, theirsTonight, nothingToLend,
      theyKeepIt, shopClosed, onItsWay(shared.mountainLake, to: Called("Maximiliana")), giftWaits,
      giftFailed,
      giftUnsaved, alreadyHadIt, untilMorning, yoursToKeep, nothingNew, everyNight, onlyYouSee,
      nameStays, linksEnd, allErased, windowsGiven, onlyThisPhone,
    ]
  }
}
