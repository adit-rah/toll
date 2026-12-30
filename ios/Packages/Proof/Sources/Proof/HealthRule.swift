import Foundation
import Pages
import Promises

/// What the health question takes away. After yes, unsure or skip: an earlier lock, a nap, a test, a
/// changed plan and "Get up for a while". Before a clear no: an earlier lock, a nap and a test.
///
/// Without the fact that says they answered no, they count as never asked. A plan that has put an offer
/// in a Snapshot has had its clear no.
private func isCareful(_ situation: Situation) -> Bool { situation.contains(.healthCaution) }

private func hadClearNo(_ now: Snapshot) -> Bool {
  !isCareful(now.situation)
    && (now.offer != nil || now.facts.value(.healthAnswer, at: now.now) == .clear)
}

/// Said to everyone after a very short night. It names a nap to warn about one.
private let warning = "coffee and naps don’t replace sleep."

/// Whether any word an offer is told by is in it at all. Asked first, because a pattern is read anew
/// each time it's used, a walk reads every phrase of every page, and most hold none of these.
private func mayOffer(_ text: String) -> Bool {
  let text = text.lowercased()
  return text.contains("nap") || text.contains("earlier") || text.contains("test")
    || text.contains("get up for a while")
}

private func offered(_ text: String, careful: Bool) -> Bool {
  guard mayOffer(text) else { return false }
  let text = text.lowercased().replacingOccurrences(of: warning, with: "")
  // Most words offer nothing, and a walk reads a great many.
  guard ["nap", "earlier", "test", "get up"].contains(where: text.contains) else { return false }
  return text.contains(/\bnaps?\b|\bearlier\b|\btests?\b/)
    || careful && text.contains("get up for a while")
}

/// Someone with trouble sleeping is never offered a nap, whatever they said to the health question.
private func isNapForTroubleSleeping(_ text: String, _ now: Snapshot) -> Bool {
  now.situation.contains(.troubleSleeping) && mayOffer(text)
    && text.lowercased().replacingOccurrences(of: warning, with: "").contains(/\bnaps?\b/)
}

private func offers(_ command: AppCommand, careful: Bool) -> Bool {
  switch command {
  case .evening(.nap): true
  case .plan(.told(let question, let answers)):
    // No answers takes an earlier one back.
    ["sooner", "test", "wantsMore", "easyStart"].contains(question) && !answers.isEmpty
      && answers != ["no"]
  case .plan(.answer(_, yes: true)): careful
  default: false
  }
}

/// Drawn, and they offer nothing: they take something away, or name what's off. Whole sentences,
/// word for word, so said any other way they're judged again.
private let offerNothing: Set = [
  "Skip, and turn tests off", "Tests are off.", "You nap",
  "Without an answer, tests and earlier nights stay off.",
  "Suggestions and tests stop until then.", "Suggestions and tests stop until you’re better.",
  "Suggestions and tests stop while you’re away.", "No tests, suggestions or questions.",
  "No questions, tests or sleep times until you turn them back on.",
]
/// The same with the day they come back.
private var comesBack: Regex<(Substring, Substring, Substring, Substring)> {
  /Suggestions and tests (start again on|stop until) (Mon|Tues|Wednes|Thurs|Fri|Satur|Sun)day, (January|February|March|April|May|June|July|August|September|October|November|December) \d{1,2}\./
}

/// What's known about sleep, which a page may tell until the question is answered.
private let toldUnanswered: Set = [
  "Daylight in the morning is linked with earlier nights.",
  "An earlier night can give you more sleep.",
]

/// The words without the sentences that may always be said.
private func judged(_ text: String, careful: Bool) -> String {
  text.matches(of: /[^.!?]+[.!?]*/)
    .map { $0.output.trimmingCharacters(in: .whitespacesAndNewlines) }
    .filter {
      !offerNothing.contains($0) && $0.wholeMatch(of: comesBack) == nil
        && (careful || !toldUnanswered.contains($0))
    }
    .joined(separator: " ")
}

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
  return canOffer(page).filter {
    guard mayOffer($0) else { return false }
    let said = judged($0, careful: careful)
    return isNapForTroubleSleeping(said, now)
      || !hadClearNo(now) && offered(said, careful: careful)
  }
}

/// Whether tapping something that sends this takes someone there.
func healthForbids(_ command: AppCommand, _ now: Snapshot) -> Bool {
  let careful = isCareful(now.situation)
  if case .evening(.nap) = command, now.situation.contains(.troubleSleeping) { return true }
  return !hadClearNo(now) && offers(command, careful: careful)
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
