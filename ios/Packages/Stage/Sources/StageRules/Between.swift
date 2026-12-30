import Foundation
import Promises

/// The page on show between a touch and its answer: the one that was touched, with each control turned
/// as it was asked to be, however many taps came on top of each other. A feature's own state is new
/// from the touch and what it reads is new from the answer, so a page drawn in between would be half
/// of each. The answer brings the new page whole, and with it whatever was refused goes back.
public struct Between: Sendable {
  private var touched: Page?
  /// The taps with no answer yet.
  private var waits: Set<Int> = []
  /// The buttons that may only be tapped once and aren't done.
  private var running: [(token: Int, id: String, since: ContinuousClock.Instant)] = []
  private var last = 0
  /// The last thing each switch or tick was asked to be, by its row.
  private var asked: [String: PageInput] = [:]

  public init() {}

  /// The buttons that are still at something a second tap would do again. They say so.
  public var atWork: Set<String> { Set(running.map(\.id)) }

  /// The token a tap is answered by. Nil when it has to be dropped: only the very same button is held
  /// back, and only when a second tap would cost something. Nothing else ever waits for it, and a
  /// switch, a choice, a number or a word is never held back: the last one is meant. Timed by a clock
  /// that only goes forward, so setting the phone's time changes nothing.
  public mutating func start(
    _ input: PageInput, _ steps: [PageStep], at now: ContinuousClock.Instant
  ) -> Int? {
    guard case .tap(let id) = input, steps.isOnce else {
      last += 1
      return last
    }
    let waits = Duration.zero..<Duration.seconds(StageNumbers.sameTapWaits)
    if running.contains(where: { $0.id == id && waits.contains($0.since.duration(to: now)) }) {
      return nil
    }
    last += 1
    running.append((last, id, now))
    return last
  }

  /// Whether the page on show stands still until something has answered.
  public var holds: Bool { touched != nil }

  /// What to draw, given the page as its feature would have it now.
  public func page(_ newest: Page?) -> Page? {
    touched?.id == newest?.id ? touched ?? newest : newest
  }

  /// `drawn` is the page the finger touched, and `newest` the one its feature would have after it.
  /// What changes only the page's own state isn't held, unless another tap still waits.
  public mutating func tapped(
    _ drawn: Page, _ input: PageInput, _ steps: [PageStep], newest: @autoclosure () -> Page?,
    token: Int
  ) {
    let waitsToo = steps.contains { $0 != .fade }
    guard waitsToo || holds else { return }
    if waitsToo { waits.insert(token) }
    if case .toggle(let id, _) = input { asked[id] = input }
    touched = drawn.turned(by: input, newest: newest)
  }

  /// Whether something was refused, as the page that's drawn now would turn again if it were asked to.
  @discardableResult
  public mutating func answered(_ token: Int, newest: @autoclosure () -> Page? = nil) -> Bool {
    waits.remove(token)
    running.removeAll { $0.token == token }
    guard waits.isEmpty, holds else { return false }
    defer { (touched, asked) = (nil, [:]) }
    guard !asked.isEmpty, let now = newest() else { return false }
    return asked.values.contains { now.turned(by: $0, newest: { nil }) != now }
  }

  /// Another page is on show, or the lock has changed this one.
  public mutating func forget() { (touched, waits, asked, running) = (nil, [], [:], []) }
}

extension Page {
  /// The same page with the control that was touched as the finger left it, and nothing else changed.
  public func turned(by input: PageInput, newest: () -> Page?) -> Page {
    let turned = parts.map { $0.turned(by: input, newest: newest) }
    return turned == parts ? self : with(turned)
  }

  func with(_ parts: [Part]) -> Page {
    Page(
      id, layout, wayOut: wayOut, step: step, title: title, lead: lead, corner: corner,
      parts: parts, main: main, others: others, tab: tab, light: light, picture: picture,
      beside: beside, finePrint: finePrint, everySecond: everySecond, saysItself: saysItself,
      over: over, pinsMain: pinsMain)
  }
}

extension Part {
  fileprivate func turned(by input: PageInput, newest: () -> Page?) -> Part {
    switch (self, input) {
    case (.rows(let rows), _): .rows(rows.turned(by: input))
    case (.group(let title, let rows), _): .group(title, rows.turned(by: input))
    case (.choices(let id, let choices, let chosen, let many), .choose(let touched, let choice))
    where id == touched:
      .choices(
        id: id, choices, chosen: many ? chosen.symmetricDifference([choice]) : [choice], many: many)
    case (.segments(let id, let choices, _), .choose(let touched, let choice)) where id == touched:
      .segments(id: id, choices, chosen: choice)
    case (.windows(let id, let choices, _, let showing), .choose(let touched, let choice))
    where id == touched:
      .windows(id: id, choices, chosen: WindowID(rawValue: choice), showing: showing)
    case (.shapes(let id, let choices, let chosen), .choose(let touched, let choice))
    where id == touched:
      .shapes(id: id, choices, chosen: .init(rawValue: choice) ?? chosen)
    case (.frameColors(let id, let colors, let chosen), .choose(let touched, let choice))
    where id == touched:
      .frameColors(id: id, colors, chosen: .init(rawValue: choice) ?? chosen)
    case (.field(let id, _, let prompt, let spoken, let opens), .type(let touched, let text))
    where id == touched:
      .field(id: id, value: text, prompt: prompt, spoken: spoken, opensTyping: opens)
    case (.timePicker(let id, let name, _, let limits), .time(let touched, let time))
    where id == touched:
      .timePicker(id: id, name: name, value: time, within: limits)
    case (.dayPicker(let id, let name, _, let from), .day(let touched, let day))
    where id == touched:
      .dayPicker(id: id, name: name, value: day, from: from)
    case (.steppers(let steppers), .step(let touched, _)):
      .steppers(steppers.map { $0.id == touched ? newest()?.stepper(touched) ?? $0 : $0 })
    default: self
    }
  }
}

extension Page {
  /// Only its feature knows what a number becomes.
  fileprivate func stepper(_ id: String) -> Stepper? {
    parts.lazy.compactMap { part -> Stepper? in
      guard case .steppers(let steppers) = part else { return nil }
      return steppers.first { $0.id == id }
    }.first
  }
}

extension [Row] {
  fileprivate func turned(by input: PageInput) -> [Row] {
    switch input {
    case .toggle(let id, let on): map { $0.id == id ? $0.turned(on) : $0 }
    case .move(let id, let place): moved(id, to: place)
    default: self
    }
  }

  private func moved(_ id: String, to place: Int) -> [Row] {
    guard let from = firstIndex(where: { $0.id == id }), indices.contains(place) else {
      return self
    }
    var rows = self
    rows.insert(rows.remove(at: from), at: place)
    return rows
  }
}

extension Row {
  fileprivate func turned(_ on: Bool) -> Row {
    let end: End =
      switch end {
      case .toggle: .toggle(on)
      case .tick: .tick(on)
      default: end
      }
    return Row(
      id, time: time, name, detail: detail, end: end, strong: strong, mark: mark, locked: locked)
  }
}
