import Promises
import Words

extension FriendWords {
  // "Go to bed."
  func saysGoToBed(_ who: Called) -> Phrase { "\(who.first) says go to bed.".phrase }
  func wouldLockUntil(_ time: String) -> Phrase {
    "Your apps would lock until \(time).".phrase
  }
  var cantLock: Phrase { "Your apps can’t be locked right now.".phrase }
  var alreadyLocked: Phrase { "Your apps are locked already.".phrase }
  var notYet: Phrase { "Not yet".phrase }
  func isntTold(_ who: Called) -> Phrase {
    "\(who.first) isn’t told if you tap “Not yet”.".phrase
  }
  var nobodySaysSo: Phrase { "Nobody says go to bed now.".phrase }

  // After the lock.
  var goodnight: Phrase { "Goodnight.".phrase }
  var arentLocked: Phrase { "Your apps aren’t locked.".phrase }
  func lockedUntil(_ time: String) -> Phrase { "Apps locked until \(time).".phrase }
  func goodnightTo(_ who: Called) -> Phrase { "Say goodnight to \(who.inside)".phrase }
  var toEveryone: Phrase { "Say it to everyone".phrase }
  var undo: Phrase { "Undo".phrase }
  func youAnd(_ who: Called, _ time: String) -> Phrase {
    "You and \(who.inside), \(time).".phrase
  }
  var tapToClose: Phrase { "Tap anywhere to close".phrase }

  // Turning in together.
  func sameMoment(_ who: Called) -> Phrase {
    "Your apps and \(who.first == "Your friend" ? "your friend’s" : "\(who.inside)’s") lock at the same moment, tonight only."
      .phrase
  }
  func yoursLock(_ who: Called) -> Phrase {
    "Yours lock then whatever \(who.inside) says.".phrase
  }
  var usualTime: Phrase { "Your usual time".phrase }
  func ask(_ who: Called) -> Phrase { "Ask \(who.inside)".phrase }
  func youAsked(_ who: Called, _ time: String) -> Phrase {
    "You asked \(who.inside) about \(time). Your apps lock then, tonight only.".phrase
  }
  func bothSaidYes(_ who: Called, _ time: String) -> Phrase {
    "You and \(who.inside) said yes to \(time), tonight only.".phrase
  }
  func turningIn(_ who: Called) -> Phrase { "Turning in with \(who.inside)".phrase }
  func youLockAt(_ time: String) -> Phrase { "Your apps lock at \(time).".phrase }
  func lockAt(_ time: String) -> Phrase { "Lock my apps at \(time)".phrase }
  func saidNotTonight(_ who: Called) -> Phrase { "\(who.first) said not tonight.".phrase }
  var useMyUsual: Phrase { "Use my usual time".phrase }
  var askAgain: Phrase { "Ask about another time".phrase }
  var nothingLocks: Phrase {
    "There’s no lock left tonight to bring forward.".phrase
  }
  func turnInWith(_ who: Called, _ time: String) -> Phrase {
    "Turn in with \(who.inside) at \(time)?".phrase
  }
  var wouldLockThen: Phrase { "Your apps would lock then, tonight only.".phrase }
  func lockAnyway(_ time: String) -> Phrase {
    "Your apps lock at \(time) either way, because that comes first.".phrase
  }
  func lockStays(_ time: String) -> Phrase { "Your apps lock at \(time) tonight.".phrase }
  var tooEarly: Phrase { "Your apps can’t lock then tonight.".phrase }
  var nobodyAsks: Phrase { "Nobody asks about tonight now.".phrase }
  func asksToTurnIn(_ who: Called, _ time: String) -> Phrase {
    "\(who.first) asks to turn in at \(time).".phrase
  }

  // Windows, lent and given.
  func lend(_ who: Called) -> Phrase { "Lend \(who.inside) a window".phrase }
  var theirsTonight: Phrase { "It’s theirs for tonight, and you keep yours.".phrase }
  func from(_ from: OwnWindow.From) -> Phrase {
    switch from {
    case .bought: "You bought it".phrase
    case .nights: "From 30 nights".phrase
    case .firstFriend: "From your first friend".phrase
    case .gift: "A gift".phrase
    }
  }
  func lend(window: Phrase) -> Phrase { "Lend \(window.text)".phrase }
  var nothingToLend: Phrase {
    "You can lend a window once you have one that isn’t free for everyone.".phrase
  }
  func give(_ who: Called) -> Phrase { "Give \(who.inside) a window".phrase }
  var theyKeepIt: Phrase { "They keep it for good. You pay once.".phrase }
  func onItsWay(_ window: Phrase?, to who: Called) -> Phrase {
    "\(window?.text ?? "Your gift") is on its way to \(who.first).".phrase
  }
  var giftWaits: Phrase { "Waiting for approval. It goes to them by itself.".phrase }
  var giftFailed: Phrase { "iPhone didn’t finish the purchase.".phrase }
  var giftUnsaved: Phrase { "iPhone couldn’t save that. You weren’t charged.".phrase }
  var alreadyHadIt: Phrase { "You already have this one.".phrase }
  var shopClosed: Phrase { "You can give a window tomorrow, by day.".phrase }
  func lentYou(_ who: Called, _ window: Phrase?) -> Phrase {
    "\(who.first) lent you \(window?.text ?? "a window").".phrase
  }
  var untilMorning: Phrase { "It’s yours until morning.".phrase }
  var hangItTonight: Phrase { "Hang it tonight".phrase }
  var keepMine: Phrase { "Keep mine".phrase }
  func gaveYou(_ who: Called, _ window: Phrase?) -> Phrase {
    "\(who.first) gave you \(window?.text ?? "a window").".phrase
  }
  var yoursToKeep: Phrase { "It’s yours to keep.".phrase }
  var saveForLater: Phrase { "Save it for later".phrase }
  var nothingNew: Phrase { "There’s no new window here.".phrase }
}
