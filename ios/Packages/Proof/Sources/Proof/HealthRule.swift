import Foundation
import Promises

/// What the health question takes away. After yes, unsure or skip: an earlier lock, a nap, a test, a
/// changed plan and "Get up for a while". Before a clear no: an earlier lock, a nap and a test.
///
/// A Snapshot says only whether to take care, so never asked and no are drawn the same. A plan that
/// has put an offer in it has had its clear no.
private func isCareful(_ situation: Situation) -> Bool { situation.contains(.healthCaution) }

private func offered(_ text: String, careful: Bool) -> Bool {
  let text = text.lowercased()
  guard ["nap", "earlier", "test", "get up"].contains(where: text.contains) else { return false }
  return text.contains(/\bnaps?\b|\bearlier\b|\btests?\b/)
    || careful && text.contains("get up for a while")
}

private func offers(_ command: AppCommand, careful: Bool) -> Bool {
  switch command {
  case .evening(.nap): true
  case .plan(.told(let question, let answers)):
    ["sooner", "test", "wantsMore", "easyStart"].contains(question) && answers != ["no"]
  case .plan(.answer(_, yes: true)): careful
  default: false
  }
}

/// Drawn, and they take tests away. Word for word: said any other way, they're judged again.
private let takesTestsAway: Set = ["Skip, and turn tests off", "Tests are off."]

/// A stepper's own buttons, "Earlier" and "Later", move an hour the person is choosing: no offer.
private func canOffer(_ value: Any) -> [String] {
  if value is Stepper {
    return Mirror(reflecting: value).children.flatMap { child in
      child.label == "less" || child.label == "more" ? [] : phrases(child.value)
    }
  }
  if value is Phrase || value is Message { return phrases(value) }
  return Mirror(reflecting: value).children.flatMap { canOffer($0.value) }
}

/// The page's words that offer it.
func healthWords(_ page: Page, _ now: Snapshot) -> [String] {
  let careful = isCareful(now.situation)
  guard careful || now.offer == nil else { return [] }
  return canOffer(page).filter { !takesTestsAway.contains($0) && offered($0, careful: careful) }
}

/// Whether tapping something that sends this takes someone there.
func healthForbids(_ command: AppCommand, _ now: Snapshot) -> Bool {
  let careful = isCareful(now.situation)
  return (careful || now.offer == nil) && offers(command, careful: careful)
}

/// The same for a message, by what it says it's about, by its buttons and by its words. Only after
/// yes, unsure or skip: a message can't say whether the question was ever asked.
func healthForbids(_ message: Message, _ situation: Situation) -> Bool {
  guard isCareful(situation) else { return false }
  var topics = message.topics.intersection([.earlierLock, .nap, .test, .planChange, .getUp])
  // Going back gives a later night again.
  if message.topics.contains(.goingBack) { topics.subtract([.earlierLock, .planChange]) }
  let said =
    ([message.title, message.detail].compactMap { $0 } + message.buttons.map(\.label))
    .flatMap { [$0.text, $0.spoken, $0.large].compactMap { $0 } }
  return !topics.isEmpty || message.buttons.contains { offers($0.command, careful: true) }
    || said.contains { offered($0, careful: true) }
}
