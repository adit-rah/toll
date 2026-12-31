import Pages
import Promises

/// One thing on a page, after the parts that belong together have been joined.
public enum Block: Sendable, Equatable {

  case part(Part)
  /// A card and the buttons that belong to it, inside its outline.
  case card(Card, [PageButton])
  /// The page's own buttons, where large text moves them out of the bottom.
  case buttons([PageButton])

  public var kind: BlockKind {
    switch self {
    case .card: .card
    case .buttons: .buttons
    case .part(let part):
      switch part {
      case .heading: .heading
      case .words: .text
      case .note: .note
      case .rows: .list
      case .choices: .choices
      case .card, .warning: .card
      case .chart, .dayBar: .chart
      case .friendWindows: .windows
      case .button: .buttons
      case .bullets: .text
      case .group: .card
      // No default, here or below, so whoever adds a part is asked about it.
      case .bigTime, .steppers, .timeBar, .field, .countdown, .undo, .appNames, .windows, .framed,
        .preview, .segments, .widget, .dragToLock, .timePicker, .dayPicker, .listening, .progress,
        .steps, .shapes, .frameColors, .linkPreview:
        .other
      }
    }
  }

  var isTappable: Bool {
    switch self {
    case .card(let card, let buttons): return card.opens != nil || !buttons.isEmpty
    case .buttons: return true
    case .part: break
    }
    guard case .part(let part) = self else { return false }
    switch part {
    case .choices, .button, .undo, .shapes, .frameColors: return true
    case .warning(_, _, let action): return action != nil
    case .rows(let rows), .group(_, let rows): return rows.contains { $0.isTappable }
    case .bigTime, .heading, .words, .note, .card, .steppers, .timeBar, .chart, .field,
      .countdown, .appNames, .windows, .friendWindows, .framed, .preview, .segments, .dayBar,
      .widget, .dragToLock, .timePicker, .dayPicker, .listening, .progress, .steps, .bullets,
      .linkPreview:
      return false
    }
  }

  /// Rows that only lead somewhere else, or switch something, are a list to read and no answers. One
  /// switch hung at the bottom, a whole page away from the words it belongs to.
  var isAnswer: Bool {
    guard case .part(.rows(let rows)) = self else { return isTappable }
    return isTappable
      && !rows.allSatisfy {
        switch $0.end {
        case .opens, .toggle: true
        default: false
        }
      }
  }

  var isNote: Bool {
    if case .part(.note) = self { true } else { false }
  }

  var isProgress: Bool {
    if case .part(.progress) = self { true } else { false }
  }

  var isWords: Bool {
    guard case .part(let part) = self else { return false }
    switch part {
    case .words, .note, .bigTime, .dragToLock: return true
    default: return false
    }
  }
}

extension Part {
  /// Something to read through before a button under it is tapped. One line on its own, such as "My
  /// weekends are different", is an extra and no list.
  var isWindows: Bool {
    if case .windows = self { true } else { false }
  }

  var isChosenFrom: Bool {
    switch self {
    case .choices(_, let choices, _, let many): many || choices.count > 1
    case .rows(let rows), .group(_, let rows):
      rows.contains { if case .tick = $0.end { true } else { false } }
    default: false
    }
  }
}

extension Row {
  public var isTappable: Bool {
    if case .nothing = end { return false }
    return true
  }
}

/// Where everything on a page goes. The stage only has to follow it.
public struct Arrangement: Sendable, Equatable {
  /// Read first, from the top.
  public var top: [Block]
  /// Sits at the bottom of what scrolls, where a thumb reaches.
  public var anchored: [Block]
  /// Stays put under what scrolls.
  public var pinned: [PageButton]
  /// Two equal answers, beside each other.
  public var sideBySide: Bool
  /// The title and lead are centered in the empty space.
  public var centered: Bool
  /// The small button that stays beside the title. After the lock it moves down within reach.
  public var corner: PageButton?
  /// Centered across, but not down: a list read awake in the night starts at the top.
  public var atTop: Bool
  /// The sentence comes after the buttons, so large text can't push them off.
  public var leadLast: Bool
  /// People choose from a list here, so the buttons stay put only while all of it is in sight.
  public var choosing: Bool
  /// What the main button confirms is among the blocks right above it, instead of under it.
  public var fineFirst: Bool
  /// The answers that move down, by day, on a phone so tall that the first is out of reach.
  public var answers: Answers?

  public static func of(_ page: Page, _ light: LightLevel, _ text: TextSize, width: Double = 342)
    -> Arrangement
  {
    let blocks = joined(page.parts)
    var top = blocks
    var anchored: [Block] = []
    switch page.layout {
    case .home:
      // Tonight hangs from the tabs, and the picture takes what's left.
      let split = blocks.prefix { $0.isWords }.count
      (top, anchored) = (Array(blocks.prefix(split)), Array(blocks.dropFirst(split)))
    case .whole:
      let split = blocks.prefix { $0.isWords }.count
      (top, anchored) = (Array(blocks.prefix(split)), Array(blocks.dropFirst(split)))
    case .above, .list:
      // A way out in words alone is no rival to the answers, so they still hang within reach.
      let bareQuestion =
        page.layout == .list && page.main == nil && page.others.allSatisfy { $0.kind == .words }
      if light.isNight {
        // Everything from the first thing that can be tapped, so a line under it can't hold it up.
        let split = blocks.firstIndex { $0.isTappable } ?? blocks.endIndex
        (top, anchored) = (Array(blocks[..<split]), Array(blocks[split...]))
      } else if bareQuestion {
        let tail = blocks.reversed().prefix { $0.isAnswer }.count
        (top, anchored) = (Array(blocks.dropLast(tail)), Array(blocks.suffix(tail)))
      } else if page.layout == .list, page.main?.enabled == false {
        // Why the button is off is read right above it.
        let tail = blocks.reversed().prefix { $0.isNote }.count
        (top, anchored) = (Array(blocks.dropLast(tail)), Array(blocks.suffix(tail)))
      } else if blocks.last?.isProgress == true {
        (top, anchored) = (Array(blocks.dropLast()), Array(blocks.suffix(1)))
      }
    }

    // A heading goes where what it heads goes.
    while !anchored.isEmpty, let last = top.last, last.kind == .heading {
      anchored.insert(last, at: 0)
      top.removeLast()
    }

    var corner = page.corner
    if light.isNight, let button = corner {
      anchored.append(.buttons([button]))
      corner = nil
    }

    var pinned = [page.main].compactMap { $0 } + page.others
    // "Well" and "Badly": the one time two buttons are filled.
    let equal = page.main != nil && page.others.first?.kind == .main
    let asked = equal || page.beside && page.main != nil && !page.others.isEmpty
    let sideBySide =
      asked && !Fit.stackPair(pinned.prefix(2).map(\.label.text), width: width, text)

    // At large sizes a button held over windows stands where they should begin to show.
    let choosing = page.parts.contains { $0.isChosenFrom || text.isAccessibility && $0.isWindows }
    if text.isAccessibility && !choosing {
      if page.layout == .home, let main = page.main, !page.pinsMain {
        // The button follows the big time, so it's never pushed off.
        anchored.insert(.buttons([main]), at: 0)
        pinned.removeAll { $0 == main }
        if !pinned.isEmpty { anchored.append(.buttons(pinned)) }
        pinned = []
      } else if page.layout == .above, !pinned.isEmpty {
        // A question's answers are read together, in their order: none is held over the others.
        anchored.append(.buttons(pinned))
        pinned = []
      } else if page.main == nil || asked, pinned.count > 1 {
        // Equal offers and pairs keep their order: pinning the first would put it under the rest.
        anchored.append(.buttons(pinned))
        pinned = []
      } else if pinned.count > 1 {
        // Only the first stays put. More would cover the page.
        anchored.append(.buttons(Array(pinned.dropFirst())))
        pinned = [pinned[0]]
      }
    }
    // Under a button that stays put, large text would hide what tapping it confirms. The two scroll
    // together, the words first, so the button is never on screen without them.
    var fineFirst = false
    if text.isAccessibility, let fine = page.finePrint, let main = page.main, !pinned.isEmpty {
      anchored = [.part(.note(fine)), .buttons([main])] + anchored
      pinned.removeAll { $0 == main }
      fineFirst = true
    }
    return Arrangement(
      top: top, anchored: anchored, pinned: pinned, sideBySide: sideBySide,
      centered: light == .awake, corner: corner, atTop: light == .awake && page.layout == .list,
      leadLast: text.isAccessibility && light == .awake && page.layout == .list
        && page.main == nil && !page.others.isEmpty, choosing: choosing,
      fineFirst: fineFirst,
      answers: .in(top, under: page.lead != nil ? .text : page.title != nil ? .title : nil, text))
  }

  static func joined(_ parts: [Part]) -> [Block] {
    var blocks: [Block] = []
    for part in parts {
      switch part {
      case .card(let card):
        blocks.append(.card(card, []))
      case .button(let button):
        if case .card(let card, let buttons) = blocks.last {
          blocks[blocks.count - 1] = .card(card, buttons + [button])
        } else {
          blocks.append(.part(part))
        }
      default:
        blocks.append(.part(part))
      }
    }
    return blocks
  }
}

extension Page {
  /// Its last thing is a field, so what's written there grows at the page's end.
  public var endsInWriting: Bool {
    if case .field = parts.last { true } else { false }
  }
}

extension Card {
  /// One line that opens something, such as "Your weekly review is ready": smaller, with an arrow.
  public var isOneLine: Bool { label == nil && detail == nil && opens != nil && apps == 0 }
  /// Whatever opens something says so, however many lines it has.
  public var showsArrow: Bool { opens != nil }
}

extension LightLevel {
  /// After the lock a choice does something at once, so it gets an arrow. Not under a picture:
  /// a question asked there is asked by day too, where its answers have none.
  public func choicesOpen(chosen: Set<String>, many: Bool, on layout: Page.Layout = .list) -> Bool {
    isNight && !many && chosen.isEmpty && layout != .above
  }
}
