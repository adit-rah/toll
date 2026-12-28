import Foundation
import Promises
import ShopRules
import Words

struct ShopWords: WordBook {
  let name: AppName
  var shared: SharedWords { SharedWords(name: name) }
  init(name: AppName) { self.name = name }
  init() { self.init(name: .current) }

  var windows: Phrase { "Windows".words }
  var changeTheView: Phrase { "Change the view behind your evening.".words }
  var free: Phrase { "Free".words }
  var oneTime: Phrase { "One-time purchase".words }
  var inUse: Phrase { "In use".words }
  var yours: Phrase { "Yours".words }
  var waiting: Phrase { "Waiting".words }
  var movingDetails: Phrase { "Moving details".words }
  var restore: Phrase { "Restore purchase".words }
  func nextFree(_ nights: Int) -> Phrase {
    "Your next free one comes after \(nights) more \(nights == 1 ? "night" : "nights").".words
  }
  func everyFor(_ price: String) -> Phrase { "Every window, \(price) once".words }
  func buy(_ price: String) -> Phrase { "Buy for \(price)".words }

  func tried(_ window: Phrase) -> Phrase { "You tried \(window.text) last night.".words }
  func backTo(_ window: Phrase) -> Phrase { "You’re back to \(window.text).".words }

  // One window.
  func about(_ id: WindowID) -> Phrase? {
    switch id.rawValue {
    case "roofs": "Smoke rises from a chimney, and the lights go out.".words
    case "sea": "One ship crosses, a long way out.".words
    case "plain": "The quietest one. Only the color changes, and nothing moves.".words
    case "lake": "Someone rows home as the light goes down.".words
    case "rain": "It rains on a street after everyone has gone in. The lamp stays on.".words
    case "train": "Hills and telegraph poles go by.".words
    case "snow": "Snow falls on one cabin, a long way off.".words
    case "wing": "Clouds drift under the wing.".words
    case "orbit": "A satellite crosses above the Earth. Cities show below it.".words
    default: nil
    }
  }
  var sixPM: Phrase { "6 pm".words }
  var tenPM: Phrase { "10 pm".words }
  var night: Phrase { "Night".words }
  var sevenAM: Phrase { "7 am".words }
  var tryTonight: Phrase { "Try it tonight".words }
  var useNow: Phrase { "Use it now".words }
  func keep(_ window: Phrase) -> Phrase { "Keep \(window.text)".words }

  // Every window.
  var every: Phrase { "Every window".words }
  /// How many are still to be had, in words.
  func theRest(_ count: Int) -> Phrase {
    let number = ["", "one", "two", "three", "four", "five", "six"]
    let which =
      count == 1
      ? "The one you don’t have"
      : "The \(count < number.count ? number[count] : "\(count)") you don’t have"
    return "\(which), and every one we add later. You pay once.".words
  }
  var sleepIsFree: Phrase { "Everything that helps you sleep is free, with or without this.".words }

  // What came of it.
  func isYours(_ window: Phrase) -> Phrase { "\(window.text) is yours.".words }
  var everyIsYours: Phrase { "Every window is yours.".words }
  var onEveryPhone: Phrase { "On every iPhone that uses your Apple Account.".words }
  func getting(_ window: Phrase) -> Phrase { "Getting \(window.text)".words }
  func staysUntilReady(_ window: Phrase) -> Phrase {
    "\(window.text) stays until it’s ready.".words
  }
  var didntFinish: Phrase { "iPhone didn’t finish the purchase.".words }
  var ifCharged: Phrase { "If you were charged, the window shows up here by itself.".words }
  var waitingForApproval: Phrase { "Waiting for approval. It shows up here by itself.".words }

  // A gift with nobody to go to, and what couldn't be saved.
  func reachedNobody(_ window: Phrase) -> Phrase {
    "Your \(window.text) gift didn’t arrive.".words
  }
  var giveOrKeep: Phrase { "Give your gift to a friend, or keep it.".words }
  var keepOrWait: Phrase { "Keep your gift, or give it once you have a friend.".words }
  var keepForMyself: Phrase { "Keep it for myself".words }
  func giveTo(_ name: String) -> Phrase {
    "Give it to \(name.isEmpty ? "your friend" : name)".words
  }
  var giftStillHere: Phrase { "iPhone couldn’t save that. Your gift is still here.".words }
  var couldntSave: Phrase { "iPhone couldn’t save that.".words }
  var nothingUsed: Phrase { "Nothing was used up. You can try again.".words }

  // Refunded and restored.
  func refunded(_ window: Phrase) -> Phrase { "Apple refunded \(window.text).".words }
  var staysUntilMorning: Phrase { "It stays until morning, then Rooftops.".words }
  var restoring: Phrase { "Asking Apple.".words }
  var restoredSome: Phrase { "Your windows are back.".words }
  var nothingToRestore: Phrase { "Nothing to restore.".words }
  var noneBought: Phrase { "No window was bought with this Apple Account.".words }
  var cantReach: Phrase { "iPhone couldn’t reach the App Store.".words }

  // Closed, and free.
  func closedUntil(_ time: TimeOfDay) -> Phrase {
    "Windows are closed until \(Format.time(time)).".words
  }
  var inTheMorning: Phrase { "You can change yours, or buy one, in the morning.".words }
  var chooseOne: Phrase { "Choose a window to keep.".words }
  var freeIsBack: Phrase { "Your free one is back.".words }
  var thirtyNights: Phrase { "That’s 30 nights, so one is free.".words }
  var forAFriend: Phrase { "For your first friend, you each get to keep one more window.".words }
  var neverEnds: Phrase { "This offer doesn’t end.".words }
  var chooseLater: Phrase { "Choose later".words }
  var chooseAWindow: Phrase { "Choose a window".words }

  var lines: [Line] {
    let lake = shared.mountainLake
    let headlines = [
      windows, every, isYours(shared.nightFlight), everyIsYours, getting(lake), didntFinish,
      refunded(shared.nightFlight), restoredSome, nothingToRestore, cantReach, restoring,
      closedUntil(TimeOfDay(22, 30)), chooseOne, reachedNobody(lake), couldntSave,
    ]
    let buttons = [
      restore, buy("$1.99"), everyFor("$6.99"), tryTonight, useNow, keep(shared.nightFlight),
      chooseLater, chooseAWindow, keepForMyself, giveTo("Maximiliana"),
    ]
    let labels = [
      free, oneTime, inUse, yours, waiting, movingDetails, sixPM, tenPM, night, sevenAM,
      tried(shared.mountainLake), backTo(shared.rooftops),
    ]
    let text =
      [
        changeTheView, nextFree(1), nextFree(29), theRest(1), theRest(6), sleepIsFree,
        onEveryPhone, staysUntilReady(shared.rooftops), ifCharged, waitingForApproval,
        staysUntilMorning, noneBought, inTheMorning, thirtyNights, forAFriend, neverEnds,
        giveOrKeep, keepOrWait, nothingUsed, giftStillHere, freeIsBack,
      ] + (Catalog.free + Catalog.forSale).compactMap { about($0) }
    return headlines.map { Line($0, .headline) } + buttons.map { Line($0, .button) }
      + labels.map { Line($0, .label) } + text.map { Line($0, .text) }
  }
}

extension String {
  fileprivate var words: Phrase { Phrase(self) }
}
