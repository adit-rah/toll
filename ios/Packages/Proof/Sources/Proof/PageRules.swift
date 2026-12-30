import Foundation
import Pages
import Promises

/// What can be read about a page from its data alone. How it looks is checked from pictures, and the
/// screen dimming only on a phone.
public enum PageRule: String, Sendable, CaseIterable {
  case oneMainButton = "one-main-button"
  case atMostTwoOthers = "at-most-2-other-buttons"
  case wayOut = "a-way-out-on-every-page"
  case noDeadEnd = "no-dead-ends"
  case leadsSomewhere = "every-button-leads-somewhere"
  case uniquePageIDs = "page-ids-are-unique"
  case uniqueControlIDs = "control-ids-are-unique-on-a-page"
  case title = "every-page-has-a-title"
  // After the lock, for someone half asleep.
  case doingNothing = "night-left-alone-it-only-fades"
  case lowerHalf = "night-nothing-to-tap-at-the-top"
  case noCostlyTap = "night-no-tap-that-cannot-be-taken-back"
  case noClocks = "night-no-time-but-lock-and-unlock"
  case nothingSwaps = "night-nothing-swaps-places"
  case nothingNew = "night-no-questions-results-offers"
  case noWork = "night-nothing-that-asks-for-work"
  case fewChoices = "night-at-most-3-choices-and-one-answer"
  case noSwitches = "night-no-switches"
  case fewButtons = "night-at-most-4-buttons-under-the-main-one"
  case noWhitePage = "night-no-white-page"
  case healthOffer = "health-nothing-an-answer-takes-away"
  case soldSaysLock = "nothing-sold-says-lock-unlock-or-block"
  case lockTruth = "lock-nothing-said-that-is-not-so"
}

public struct PageFault: Sendable, CustomStringConvertible {
  public let rule: PageRule
  public let page: PageID
  public let what: String

  public var description: String { "\(rule.rawValue): \(page.rawValue): \(what)" }
}

/// Buttons that belong to the parts and not to the page.
private func partButtons(_ page: Page) -> [PageButton] {
  page.parts.compactMap { part in
    switch part {
    case .button(let button): button
    case .warning(_, _, let action): action
    default: nil
    }
  }
}

/// Faults that can be seen in one drawing of one page.
func look(_ page: Page, _ now: Snapshot) -> [(PageRule, String)] {
  var faults: [(PageRule, String)] = []
  let filled = (page.others + partButtons(page)).filter { $0.kind == .main }
  if page.light == .awakeAtNight {
    if page.main != nil || !filled.isEmpty {
      faults.append((.oneMainButton, "a filled button on a page for someone awake at night"))
    }
    if page.others.count > 4 { faults.append((.atMostTwoOthers, "\(page.others.map(\.id))")) }
  } else {
    // Two filled buttons are right only when they're the two equal answers to a question.
    // The stage draws `main` beside a filled first button, with "Skip" in words under them.
    let withSkip = page.main?.kind == .main && page.others.map(\.kind) == [.main, .words]
    let equal = page.main == nil && page.others.count == 2 && filled.count == 2
    if !filled.isEmpty, !equal, !withSkip {
      faults.append((.oneMainButton, "\(filled.map(\.id)) filled besides the main button"))
    }
    if page.others.count > 2 { faults.append((.atMostTwoOthers, "\(page.others.map(\.id))")) }
  }
  if let main = page.main, main.kind != .main, main.kind != .delete {
    faults.append((.oneMainButton, "the main button isn't a filled one: \(main.id)"))
  }
  let controls = page.controls(at: now.now)
  if Set(controls).count != controls.count {
    faults.append((.uniqueControlIDs, "two things answer to one name: \(controls)"))
  }
  let bigTime = page.parts.contains { if case .bigTime = $0 { true } else { false } }
  if (page.title?.text ?? "").isEmpty, !(page.layout == .home && bigTime) {
    faults.append((.title, "no title"))
  }
  if now.lock.isNight { faults += lookAtNight(page, now) }
  faults += healthWords(page, now).map { (.healthOffer, "\"\($0)\"") }
  faults += soldWords(page).map { (.soldSaysLock, "\"\($0)\"") }
  faults += lockClaims(page, now).map { (.lockTruth, "\"\($0)\" while \(now.lock.state)") }
  return faults
}

private func lookAtNight(_ page: Page, _ now: Snapshot) -> [(PageRule, String)] {
  var faults: [(PageRule, String)] = []
  if page.corner != nil { faults.append((.lowerHalf, "a button beside the title")) }
  if page.light == .paper { faults.append((.noWhitePage, "drawn as paper")) }
  if page.main == nil, page.wayOut == nil, page.tab == nil {
    faults.append((.wayOut, "no way to leave it alone"))
  }
  var choices = 0
  for part in page.parts {
    switch part {
    case .steppers, .field: faults.append((.lowerHalf, "a stepper or a field"))
    case .bigTime(_, _, _, _, .some): faults.append((.lowerHalf, "the big time can be tapped"))
    case .chart, .dayBar, .windows, .widget:
      faults.append((.nothingNew, "a chart, a shop or a widget"))
    case .timeBar, .segments, .timePicker, .dayPicker, .listening, .progress, .shapes,
      .frameColors, .linkPreview:
      faults.append((.noWork, "a part that asks for work or shows something new"))
    case .choices(_, let some, _, let many):
      choices += some.count
      if many { faults.append((.fewChoices, "a question with several answers")) }
    case .rows(let rows), .group(_, let rows):
      if rows.contains(where: { if case .toggle = $0.end { true } else { false } }) {
        faults.append((.noSwitches, "a switch"))
      }
    default: break
    }
  }
  if choices > Numbers.mostChoicesAtNight { faults.append((.fewChoices, "\(choices) choices")) }
  let buttons = page.others + partButtons(page)
  if buttons.count > Numbers.mostButtonsAtNight {
    faults.append((.fewButtons, "\(buttons.map(\.id))"))
  }
  for button in [page.corner, page.main].compactMap({ $0 }) + buttons where button.kind == .delete {
    faults.append((.noCostlyTap, "\(button.id) deletes"))
  }
  return faults + clocks(page, now).map { (.noClocks, "\"\($0)\"") }
}

/// Sentences that say a time to work out. "For 5 minutes", never "until 1:21 am": the lock's own two
/// times are the only ones allowed. The widget is the one place that says a time, because iPhone may
/// draw it late, and its words aren't looked at.
private func clocks(_ page: Page, _ now: Snapshot) -> [String] {
  let allowed = [now.lock.span?.lock, now.lock.span?.unlock].compactMap { date in
    date.map { now.calendar.dateComponents([.hour, .minute], from: $0) }
  }
  func isAllowed(_ said: Int, _ minute: Int, _ half: Int?) -> Bool {
    allowed.contains { time in
      guard let hour = time.hour, time.minute == minute else { return false }
      if let half { return hour == said % 12 + half }
      return hour % 12 == said % 12
    }
  }
  return phrases(page).filter { text in
    let lower = text.lowercased()
    if lower.contains("midnight"), !isAllowed(12, 0, 0) { return true }
    if lower.contains("noon"), lower.contains(/\bnoon\b/), !isAllowed(12, 0, 12) { return true }
    // A time has a digit, and most sentences have none.
    guard lower.contains(where: \.isNumber) else { return false }
    return lower.matches(of: /(\d{1,2})(?::(\d{2})|(?=\s*[ap]\.?m\b))(\s*[ap]\.?m)?/).contains {
      let half = $0.3.map { $0.contains("p") ? 12 : 0 }
      return !isAllowed(Int($0.1) ?? -1, $0.2.flatMap { Int($0) } ?? 0, half)
    }
  }
}

/// Every sentence the page can show or say, wherever it sits, the shorter words for large text too.
func phrases(_ value: Any) -> [String] {
  wholePhrases(value).flatMap { [$0.text] + [$0.spoken, $0.large].compactMap { $0 } }
}

/// The same, each kept in one piece. A widget's words aren't among them.
func wholePhrases(_ value: Any) -> [Phrase] {
  if let phrase = value as? Phrase { return [phrase] }
  if value is Message { return [] }
  return Mirror(reflecting: value).children.flatMap { wholePhrases($0.value) }
}

/// A command that can't be undone by another tap before morning.
func isCostly(_ command: AppCommand) -> Bool {
  switch command {
  case .lock(.deleteEverything), .lock(.setUsual), .lock(.setRules), .lock(.saveDaytime),
    .lock(.deleteDaytime), .lock(.deletePlace), .plan(.forget), .plan(.forgetEverything),
    .lock(.skipTonight), .evening(.deleteTask), .friends(.takeDown),
    .friends(.goQuiet), .friends(.turnOff), .window(.buy), .plan(.startOver), .plan(.remove):
    true
  default: false
  }
}
