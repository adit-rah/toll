import Foundation
import Pages
import Promises
import Words

/// What VoiceOver says, in the order it says it. The words come from the same page as the screen, so
/// the two can't disagree.
public struct Spoken: Sendable, Equatable {
  public enum Trait: Sendable, Equatable { case header, button, selected, toggle }
  public let label: String
  public let traits: [Trait]

  public init(_ label: String, _ traits: [Trait] = []) {
    self.label = label
    self.traits = traits
  }
}

public enum Reading {
  /// Said without waiting to be found, when a tap led to a page that says something went wrong.
  /// While iPhone is still asked for something, its answer comes first.
  public static func atOnce(_ page: Page, after input: PageInput, _ steps: [PageStep]) -> String? {
    let asksIPhone = steps.contains {
      switch $0 {
      case .ask, .chooseApps, .call, .text, .openLink, .share: true
      case .send, .go, .back, .close, .fade, .listen, .stopListening: false
      }
    }
    guard page.saysItself, input != .leftAlone, !asksIPhone else { return nil }
    let first = page.parts.lazy.compactMap { if case .words(let words) = $0 { words } else { nil } }
    return sentence([page.title, page.lead, first.first])
  }

  /// Pieces of one thing, said as one sentence.
  public static func sentence(_ pieces: [Phrase?]) -> String {
    pieces.compactMap { $0?.voice }
      .map { $0.hasSuffix(".") ? String($0.dropLast()) : $0 }
      .filter { !$0.isEmpty }
      .joined(separator: ", ")
  }

  public static func row(_ row: Row, apps: String = StageWords().apps.text) -> Spoken {
    var pieces: [Phrase?] = [row.time, row.name, row.detail]
    var traits: [Spoken.Trait] = []
    switch row.end {
    case .nothing(let value): pieces.append(value)
    case .opens(let value):
      pieces.append(value)
      traits = [.button]
    case .toggle(let on):
      traits = on ? [.toggle, .selected] : [.toggle]
    case .tick(let on):
      traits = on ? [.button, .selected] : [.button]
    case .apps(let shown, let more):
      pieces.append(Phrase("\(apps) \(shown)"))
      pieces.append(more)
      traits = [.button]
    case .button(let label):
      pieces.append(label)
      traits = [.button]
    case .leaves: traits = [.button]
    }
    return Spoken(sentence(pieces), traits)
  }

  public static func bigTime(above: Phrase, value: Phrase, below: Phrase?, opens: Bool) -> Spoken {
    let first = Phrase("\(above.voice) \(value.voice)")
    return Spoken(sentence([first, below]), opens ? [.header, .button] : [.header])
  }

  public static func choice(_ choice: Choice, chosen: Bool) -> Spoken {
    Spoken(sentence([choice.name, choice.detail]), chosen ? [.button, .selected] : [.button])
  }

  static func buttons(_ buttons: [PageButton]) -> [Spoken] {
    buttons.map { Spoken($0.label.voice, [.button]) }
  }

  static func part(_ part: Part) -> [Spoken] {
    switch part {
    case .bigTime(let above, let value, let below, _, let opens):
      return [bigTime(above: above, value: value, below: below, opens: opens != nil)]
    case .heading(let words), .smallHeading(let words): return [Spoken(words.voice, [.header])]
    case .words(let words), .note(let words), .listening(let words): return [Spoken(words.voice)]
    case .warning(let words, let detail, let action):
      return [Spoken(sentence([words, detail]))] + buttons([action].compactMap { $0 })
    case .timePicker(_, let name, _, _), .dayPicker(_, let name, _, _): return [Spoken(name.voice)]
    case .progress(_, _, let spoken): return [Spoken(spoken.voice)]
    case .steps(let steps):
      return steps.enumerated().map { Spoken(sentence([Phrase("\($0.offset + 1)"), $0.element])) }
    case .bullets(let lines): return lines.map { Spoken($0.voice) }
    case .shapes(_, let choices, let chosen):
      return choices.map { choice($0, chosen: $0.id == chosen.rawValue) }
    case .frameColors(_, let colors, let chosen):
      return colors.map {
        Spoken($0.name.voice, $0.frame == chosen ? [.button, .selected] : [.button])
      }
    case .linkPreview(_, let title, let detail): return [Spoken(sentence([title, detail]))]
    case .group(let title, let rows):
      return [Spoken(title.voice, [.header])] + rows.map { row($0) }
    case .rows(let rows): return rows.map { row($0) }
    case .choices(_, let choices, let chosen, _):
      return choices.map { choice($0, chosen: chosen.contains($0.id)) }
    case .card(let card):
      let said = sentence([card.label, card.title, card.detail])
      return [Spoken(said, card.opens == nil ? [] : [.button])]
    case .steppers(let steppers):
      return steppers.flatMap { one in
        let buttons = one.steps ? [one.less, one.more].map { Spoken($0.voice, [.button]) } : []
        return [Spoken(sentence([one.name, one.value]))] + buttons
      }
    case .timeBar(let bar): return [Spoken(sentence([bar.label] + bar.marks))]
    case .chart(let chart): return [Spoken(chart.spoken.voice)]
    case .field(_, let value, let prompt, _, _):
      return [Spoken(value.isEmpty ? prompt.voice : value)]
    case .countdown(let words, _): return [Spoken(words.voice)]
    case .undo(_, let words, _): return [Spoken(words.voice, [.button])]
    case .appNames(_, let more, _): return more.map { [Spoken($0.voice)] } ?? []
    case .windows(_, let choices, let chosen, _):
      return choices.map {
        Spoken(sentence([$0.name, $0.detail]), $0.id == chosen ? [.button, .selected] : [.button])
      }
    case .friendWindows(let tiles):
      return tiles.map { Spoken(sentence([$0.name, $0.detail]), [.button]) }
    case .framed, .preview: return []
    case .segments(_, let choices, let chosen):
      return choices.map { choice($0, chosen: $0.id == chosen) }
    case .button, .pair: return buttons(part.buttons)
    case .dayBar(let slices, let from, let to):
      return [Spoken(sentence([from] + slices.map(\.label) + [to]))]
    case .widget(let message, _): return [Spoken(sentence([message.title, message.detail]))]
    case .dragToLock(_, let before, _): return [Spoken(before.voice)]
    }
  }

  /// The page from top to bottom: the way out, the headline, the parts in their places, the buttons,
  /// then the tabs.
  public static func page(_ page: Page, _ arrangement: Arrangement) -> [Spoken] {
    let shared = SharedWords()
    var said: [Spoken] = []
    switch page.wayOut {
    case .back: said.append(Spoken(shared.back.voice, [.button]))
    case .close: said.append(Spoken(shared.close.voice, [.button]))
    case .anywhere, nil: break
    }
    if let step = page.step { said.append(Spoken(step.voice)) }
    if let title = page.title { said.append(Spoken(title.voice, [.header])) }
    if let lead = page.lead { said.append(Spoken(lead.voice)) }
    if let corner = arrangement.corner { said += buttons([corner]) }
    for block in arrangement.top + arrangement.anchored {
      switch block {
      case .part(let one): said += part(one)
      case .card(let card, let own): said += part(.card(card)) + buttons(own)
      case .buttons(let some): said += buttons(some)
      }
    }
    said += buttons(arrangement.pinned)
    if let fine = page.finePrint, !arrangement.fineFirst { said.append(Spoken(fine.voice)) }
    if case .anywhere(let words) = page.wayOut { said.append(Spoken(words.voice, [.button])) }
    if let tab = page.tab {
      let names = [shared.tonight, shared.sleep, shared.friends, shared.settings]
      said += zip(Page.Tab.allCases, names).map {
        Spoken($1.voice, $0 == tab ? [.button, .selected] : [.button])
      }
    }
    return said
  }
}
