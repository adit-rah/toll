import Promises
import Words

struct AboutWords: WordBook {
  let name: AppName
  init(name: AppName) { self.name = name }
  init() { self.init(name: .current) }

  var about: Phrase { "About \(name)".phrase }
  let notWorking = Phrase("Something isn’t working")
  var send: Phrase { "Send \(name) to someone".phrase }
  let privacy = Phrase("Privacy policy")
  let terms = Phrase("Terms")
  let restore = Phrase("Restore purchase")
  let version = Phrase("Version")
  let notMade = Phrase("This iPhone is full, so nothing was saved.")

  // MARK: How it makes money
  var money: Phrase { "How \(name) makes money".phrase }
  var free: Phrase {
    "\(name) is free, with no subscription. Whatever’s free today stays free.".phrase
  }
  let whatWeSell = Phrase("What we sell")
  let windowsAreSold = Phrase(
    "Other windows, such as a lake or a night train. You pay once for each.")
  let whatWeDont = Phrase("What we don’t sell")
  let neverYourNights = Phrase(
    "Your nights. They stay on your iPhone unless you choose to send them to us. "
      + "There are no ads.")
  let seeTheWindows = Phrase("See the windows")

  let factsFrom = Phrase("Where our facts come from")

  var lines: [Line] {
    [about, money].map { Line($0, .headline) }
      + [free, windowsAreSold, neverYourNights, notMade]
      .map { Line($0, .text) }
      + [seeTheWindows].map { Line($0, .button) }
      + [factsFrom, notWorking, send, privacy, terms, restore, version, whatWeSell, whatWeDont]
      .map { Line($0, .label) }
  }
}
