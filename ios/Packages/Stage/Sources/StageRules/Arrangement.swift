import Look
import Pages
import Promises

/// Where everything on a page goes. The stage only has to follow it.
public struct Arrangement: Sendable, Equatable {
  /// Read first, from the top.
  public var top: [Block]
  /// Hangs at the bottom of what scrolls: what's spare on the page is over it.
  public var anchored: [Block]
  /// Stays put under what scrolls.
  public var pinned: [Block]
  /// The small button that stays at the top. After the lock it moves down within reach.
  public var corner: PageButton?
  /// People choose from a list here, so the buttons stay put only while all of it is in sight.
  public var choosing: Bool
  /// Large words and a large button leave little between them. The buttons stay put only while the first
  /// row or control is whole over them: it's what the page is for. Where someone writes they always stay,
  /// over the keyboard: all they cover is the empty part of the field, and out of sight nobody can finish.
  public var showsFirst: Bool

  public static func of(_ page: Page, _ light: LightLevel, _ text: TextSize, width: Double = 345)
    -> Arrangement
  {
    let blocks = page.parts.map(Block.part)
    // Beside the title, or in the line of the way out.
    let isUp = page.corner != nil && !light.isNight
    let inTitle = isUp && !page.hasWayOutBar ? page.corner : nil
    var top: [Block] = page.above.map { [.part(.note($0))] } ?? []
    if page.title != nil || inTitle != nil { top.append(.title(page.title, inTitle)) }
    if let lead = page.lead { top.append(.lead(lead)) }
    var anchored: [Block] = []
    switch page.layout {
    case .home:
      // Tonight hangs from the tabs, and the view has what's left.
      let split = blocks.prefix { $0.isWords }.count
      top += blocks.prefix(split)
      anchored += blocks.dropFirst(split)
    case .view:
      // The title stands on its level, and what a thumb is for near the thumb.
      let low = page.partsNearTheThumb
      top += blocks.dropLast(low)
      anchored += blocks.suffix(low)
      if page.showsWindowAmongWords(text), let picture = page.picture {
        anchored.append(.window(picture))
      }
    case .list:
      // Why the button is off is read right above it.
      let tail =
        blocks.last?.isProgress == true
        ? 1 : page.main?.enabled == false ? blocks.reversed().prefix { $0.isNote }.count : 0
      top += blocks.dropLast(tail)
      anchored += blocks.suffix(tail)
    }
    // A heading goes where what it heads goes.
    while !anchored.isEmpty, let last = top.last, last.kind == .heading {
      anchored.insert(last, at: 0)
      top.removeLast()
    }
    if light.isNight, let button = page.corner { anchored.append(.part(.button(button))) }

    var pinned = page.buttons(width: width, text)
    // At large sizes a button held over windows stands where they should begin to show.
    let choosing =
      !page.pinsMain
      && page.parts.contains { $0.isChosenFrom || text.isAccessibility && $0.isWindows }
    // What a button confirms is read before it. With none to press it's a note at the end.
    if let fine = page.finePrint {
      if page.main == nil { pinned.append(.fine(fine)) } else { pinned.insert(.fine(fine), at: 0) }
    }
    if text.isAccessibility {
      if page.finePrint != nil || page.tab != nil && page.layout == .list {
        // Held under large text a button would hide what tapping it confirms. The two scroll together.
        // And over the tabs, which stay put already, a large one would leave hardly any of the page.
        anchored += pinned
        pinned = []
      } else if !choosing, page.layout == .home, page.main != nil, !page.pinsMain {
        // The main button follows the big time, so it's never pushed off.
        let isMain = { (block: Block) in block.holds(page.main) }
        anchored = pinned.filter(isMain) + anchored + pinned.filter { !isMain($0) }
        pinned = []
      } else if !choosing, pinned.count > 1 {
        // A question's answers are read together, in their order, and so are equal offers. Elsewhere only
        // the main button stays put: more would cover the page.
        let areEqual = page.beside || page.others.first?.kind == .main
        let stays = page.layout == .view || areEqual ? nil : page.main
        anchored += pinned.filter { !$0.holds(stays) }
        pinned.removeAll { !$0.holds(stays) }
      }
    }
    // The buttons that call someone say what a sentence over them says, and large text would push them
    // off the first screen with it.
    if text.isAccessibility, light == .awake, page.layout == .list, page.main == nil,
      !page.others.isEmpty, let lead = page.lead
    {
      top.removeAll { $0.kind == .lead }
      let place = anchored.lastIndex { !$0.isFine }.map { $0 + 1 } ?? 0
      anchored.insert(.lead(lead), at: place)
    }
    let showsFirst =
      text.isAccessibility && !page.pinsMain && !pinned.isEmpty && page.parts.contains { $0.isUsed }
      && !page.parts.contains { if case .field = $0 { true } else { false } }
    if case .anywhere(let words) = page.wayOut { pinned.append(.leave(words)) }
    return Arrangement(
      top: top, anchored: anchored, pinned: pinned,
      corner: inTitle == nil && isUp ? page.corner : nil,
      choosing: choosing, showsFirst: showsFirst)
  }
}

extension Page {
  /// Back or Close is drawn at its top.
  public var hasWayOutBar: Bool {
    switch wayOut {
    case .back, .close: true
    case .anywhere, nil: false
    }
  }

  /// How many of its last parts stand low under a view, with its buttons: answers and ways on, and what's
  /// said under or between those. Words follow the title, and so do a picture, a wheel and boxes to tick.
  /// What's said straight over a button, after the line under the title, is about that button.
  var partsNearTheThumb: Int {
    let end = parts.reversed().prefix { $0.isForAThumb || $0.isSaid }
    guard layout == .view, !end.isEmpty else { return 0 }
    let hasButtons = main != nil || !others.isEmpty
    if end.count == parts.count, lead != nil, hasButtons, end.allSatisfy(\.isSaid) {
      return end.count
    }
    let words = end.reversed().prefix { $0.isSaid && !$0.isProgress }.count
    // Why the button can't be used is read right over it.
    if words == end.count { return main?.enabled == false ? words : 0 }
    return end.count - words
  }

  /// Whether it's about a window, and large words leave none behind them.
  func showsWindowAmongWords(_ text: TextSize) -> Bool {
    guard layout == .view, text.dropsPicture, case .window = picture else { return false }
    return true
  }

  /// Its own buttons, from the top down. The main one is the lowest, where a thumb is, and only what
  /// skips or leaves in words stands under it.
  func buttons(width: Double, _ text: TextSize) -> [Block] {
    var (rest, lowest) = (others, [main].compactMap { $0 })
    // "Well" and "Badly": the one time two buttons are filled.
    let equal = others.first?.kind == .main
    if let main, let other = others.first, equal || beside {
      rest.removeFirst()
      let stacked = Fit.stackPair([main.label.text, other.label.text], width: width, text)
      if !stacked {
        return Page.split(rest, around: [.part(.pair(main, other))])
      }
      lowest = equal ? [main, other] : [other, main]
    }
    return Page.split(rest, around: lowest.map { .part(.button($0)) })
  }

  private static func split(_ others: [PageButton], around lowest: [Block]) -> [Block] {
    let blocks = { (some: [PageButton]) in some.map { Block.part(.button($0)) } }
    return blocks(others.filter { $0.kind != .words }) + lowest
      + blocks(others.filter { $0.kind == .words })
  }

  /// Its last thing is a field, so what's written there grows at the page's end.
  public var endsInWriting: Bool {
    if case .field = parts.last { true } else { false }
  }
}
