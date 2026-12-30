import Look
import Pages
import Promises

/// What keeps the things people tap where a thumb gets to them. Heights are in points above the safe
/// bottom.
public enum Reach {
  /// The room kept under the lowest button after the lock. It's the first thing to go when a page is
  /// short of room. `spare` is what would be left over without it: nil until the page is measured.
  /// `under` is what the page already leaves there.
  public static func nightGap(
    _ page: Page, night: Bool, safeBottom: Double, spare: Double?, under: Double = 0
  ) -> Double {
    // The tabs, or a tap anywhere, are lower than any button.
    if case .anywhere = page.wayOut { return 0 }
    guard night, page.tab == nil, safeBottom >= StageNumbers.drawnSafeBottom else { return 0 }
    return max(0, min(StageNumbers.nightGap - under, spare ?? .infinity))
  }

  /// How far a question's answers move down together, so that the middle of the first is no higher
  /// than a thumb reaches. The room goes under the words, and only room that's to spare.
  public static func lowered(firstAnswer height: Double, spare: Double) -> Double {
    max(0, min(height - StageNumbers.highestAnswer, spare))
  }

  /// Buttons someone could only get to in a top corner. A tab's own page may keep one small button
  /// there for what can wait.
  public static func onlyAtTheTop(_ page: Page) -> [String] {
    guard let corner = page.corner, page.tab == nil else { return [] }
    let inPage = page.parts.contains { if case .button(corner) = $0 { true } else { false } }
    return inPage || page.others.contains(corner) ? [] : [corner.id]
  }
}

/// A question's answers, and where they start among the blocks at the top of a page.
public struct Answers: Sendable, Equatable {
  /// The first block that moves: the answers, or the heading over them.
  public let start: Int
  /// From the end of what's above to the middle of the first answer.
  public let toFirst: Double

  static func `in`(_ blocks: [Block], under above: BlockKind?, _ text: TextSize) -> Answers? {
    guard let index = blocks.firstIndex(where: \.isChosenFrom) else { return nil }
    func gap(over place: Int) -> Double {
      let before = place == 0 ? above : blocks[place - 1].kind
      return before.map { BlockKind.gap($0, blocks[place].kind) } ?? 0
    }
    let half = blocks[index].firstAnswer / 2
    guard index > 0, blocks[index - 1].kind == .heading else {
      return Answers(start: index, toFirst: gap(over: index) + half)
    }
    let heading = TypeStyle.heading.lineHeight * text.scale
    return Answers(
      start: index - 1, toFirst: gap(over: index - 1) + heading + gap(over: index) + half)
  }
}

extension Block {
  var isChosenFrom: Bool {
    if case .part(let part) = self { part.isChosenFrom } else { false }
  }

  /// The least height of the first thing in it to choose. Taller words only bring its middle lower.
  fileprivate var firstAnswer: Double {
    guard case .part(let part) = self else { return 0 }
    switch part {
    case .choices(_, let choices, _, _):
      return choices.first?.detail == nil ? Metrics.Button.height : Metrics.Row.twoLines
    case .rows(let rows), .group(_, let rows):
      return rows.first?.detail == nil ? Metrics.Row.oneLine : Metrics.Row.twoLines
    default: return 0
    }
  }
}
