import Foundation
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
}

public struct PageFault: Sendable, CustomStringConvertible {
  public let rule: PageRule
  public let page: PageID
  public let what: String

  public var description: String { "\(rule.rawValue): \(page.rawValue): \(what)" }
}

/// Everything on a page someone can tap, in the order it's drawn.
func inputs(of page: Page, _ now: Snapshot) -> [PageInput] {
  var found: [PageInput] = [page.corner, page.main].compactMap { $0 }.filter(\.enabled).map {
    .tap($0.id)
  }
  found += page.others.filter(\.enabled).map { .tap($0.id) }
  for part in page.parts {
    switch part {
    case .bigTime(_, _, _, _, let opens): found += opens.map { [.tap($0)] } ?? []
    case .card(let card): found += card.opens.map { [.tap($0)] } ?? []
    case .rows(let rows), .group(_, let rows):
      for row in rows {
        switch row.end {
        case .toggle(let on): found.append(.toggle(row.id, !on))
        case .nothing: break
        case .opens, .tick, .apps, .button: found.append(.tap(row.id))
        }
        if case .handle = row.mark {
          found += [.move(row.id, to: 0), .move(row.id, to: rows.count - 1)]
        }
      }
    case .choices(let id, let choices, _, _): found += choices.map { .choose(id, $0.id) }
    case .windows(let id, let windows, _, _): found += windows.map { .choose(id, $0.id.rawValue) }
    case .friendWindows(let tiles): found += tiles.map { .tap($0.id.uuidString) }
    case .steppers(let steppers):
      for stepper in steppers where stepper.steps {
        found += [.step(stepper.id, -1), .step(stepper.id, 1)]
      }
    case .field(let id, _, _, _): found.append(.type(id, "Call mum"))
    case .undo(let id, _, let until): if until > now.now { found.append(.tap(id)) }
    case .dragToLock(let id, _, _): found.append(.tap(id))
    case .button(let button): if button.enabled { found.append(.tap(button.id)) }
    case .segments(let id, let choices, _): found += choices.map { .choose(id, $0.id) }
    case .warning(_, _, let action):
      if let action, action.enabled { found.append(.tap(action.id)) }
    case .timePicker(let id, _, let value): found.append(.time(id, value.adding(5)))
    case .dayPicker(let id, _, let value, _):
      found.append(.day(id, value.addingTimeInterval(24 * 60 * 60)))
    case .shapes(let id, let choices, _): found += choices.map { .choose(id, $0.id) }
    case .frameColors(let id, let colors, _):
      found += colors.map { .choose(id, $0.frame.rawValue) }
    case .heading, .words, .note, .timeBar, .chart, .countdown, .appNames, .framed, .widget,
      .preview, .dayBar, .listening, .progress, .steps, .bullets, .linkPreview:
      break
    }
  }
  return found
}

/// The ids of the page's controls from top to bottom.
func controls(of page: Page, _ now: Snapshot) -> [String] {
  var seen: [String] = []
  for input in inputs(of: page, now) {
    let id =
      switch input {
      case .tap(let id), .toggle(let id, _), .step(let id, _), .type(let id, _), .move(let id, _),
        .time(let id, _), .day(let id, _):
        id
      case .choose(let id, let choice): "\(id)/\(choice)"
      case .leftAlone, .answered: ""
      }
    if seen.last != id { seen.append(id) }
  }
  return seen
}

/// Faults that can be seen in one drawing of one page.
func look(_ page: Page, _ now: Snapshot) -> [(PageRule, String)] {
  var faults: [(PageRule, String)] = []
  let belonging = page.parts.compactMap { part -> PageButton? in
    if case .button(let button) = part { button } else { nil }
  }
  let filled = (page.others + belonging).filter { $0.kind == .main }
  if page.light == .awakeAtNight {
    if page.main != nil || !filled.isEmpty {
      faults.append((.oneMainButton, "a filled button on a page for someone awake at night"))
    }
    if page.others.count > 4 { faults.append((.atMostTwoOthers, "\(page.others.map(\.id))")) }
  } else {
    // Two filled buttons are right only when they're the two equal answers to a question.
    if !filled.isEmpty, !(page.main == nil && page.others.count == 2 && filled.count == 2) {
      faults.append((.oneMainButton, "\(filled.map(\.id)) filled besides the main button"))
    }
    if page.others.count > 2 { faults.append((.atMostTwoOthers, "\(page.others.map(\.id))")) }
  }
  let ids = controls(of: page, now)
  if Set(ids).count != ids.count { faults.append((.uniqueControlIDs, "\(ids)")) }
  let bigTime = page.parts.contains { if case .bigTime = $0 { true } else { false } }
  if (page.title?.text ?? "").isEmpty, !(page.layout == .home && bigTime) {
    faults.append((.title, "no title"))
  }
  if now.lock.isNight { faults += lookAtNight(page, now) }
  return faults
}

private func lookAtNight(_ page: Page, _ now: Snapshot) -> [(PageRule, String)] {
  var faults: [(PageRule, String)] = []
  if page.corner != nil { faults.append((.lowerHalf, "a button beside the title")) }
  for part in page.parts {
    switch part {
    case .steppers, .field: faults.append((.lowerHalf, "a stepper or a field"))
    case .bigTime(_, _, _, _, .some): faults.append((.lowerHalf, "the big time can be tapped"))
    case .chart, .dayBar, .windows, .widget:
      faults.append((.nothingNew, "a chart, a shop or a widget"))
    default: break
    }
  }
  for button in [page.corner, page.main].compactMap({ $0 }) + page.others
  where button.kind == .delete {
    faults.append((.noCostlyTap, "\(button.id) deletes"))
  }
  let allowed = [now.lock.span?.lock, now.lock.span?.unlock].compactMap { date in
    date.map { now.calendar.dateComponents([.hour, .minute], from: $0) }
  }
  // The widget is the one place a time is said, because iPhone may draw it late.
  for text in phrases(page) {
    for match in text.matches(of: /(\d{1,2})(?::(\d{2})|(?=\s*[ap]m\b))(\s*[ap]m)?/) {
      let said = Int(match.1) ?? -1
      let minute = match.2.flatMap { Int($0) } ?? 0
      let half = match.3.map { $0.contains("p") ? 12 : 0 }
      let matches = allowed.contains { time in
        guard let hour = time.hour, time.minute == minute else { return false }
        if let half { return hour == said % 12 + half }
        return hour % 12 == said % 12
      }
      if !matches { faults.append((.noClocks, "\"\(text)\"")) }
    }
  }
  return faults
}

/// Every sentence the page can show or say, wherever it sits.
private func phrases(_ value: Any) -> [String] {
  if let phrase = value as? Phrase { return [phrase.text] + [phrase.spoken].compactMap { $0 } }
  if value is Message { return [] }
  return Mirror(reflecting: value).children.flatMap { phrases($0.value) }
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
