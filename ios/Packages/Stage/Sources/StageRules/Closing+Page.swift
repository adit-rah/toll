import Look
import Pages
import Promises

extension Closing.Drawn {
  /// The part of the gap over the buttons that's theirs.
  public static let overButtons = Metrics.Space.near

  /// Under what's anchored at the foot of a page.
  public static func under(_ page: Page, _ arranged: Arrangement) -> Double {
    page.layout == .home && !arranged.pinned.isEmpty ? Metrics.Space.apart : Metrics.Space.medium
  }

  /// The gap over the buttons that belongs to the page, not to them: under what's anchored, or the
  /// least room between the words and the foot. A page with a handle to drag has neither.
  public static func above(_ page: Page, _ arranged: Arrangement) -> Double {
    if !arranged.anchored.isEmpty { return under(page, arranged) }
    let handle = page.parts.contains { if case .dragToLock = $0 { true } else { false } }
    return handle ? 0 : Metrics.Gap.wordsToWhatTheyIntroduce
  }

  /// What one page has to give. `margin` is what's under its lowest button.
  public static func of(
    _ page: Page, _ arranged: Arrangement, _ night: Bool, _ text: TextSize, width: Double,
    margin: Double
  ) -> Closing.Drawn {
    let buttons = arranged.pinned
    let titled = page.title != nil
    let first = arranged.top.first.map {
      BlockKind.gap(page.lead != nil ? .text : .title, $0.kind)
    }
    // A label over two lines is taller than the touch size already, so there's nothing to take.
    let words = buttons.filter {
      $0.kind == .words
        && Fit.width(of: $0.label.text, size: TypeStyle.button.size, text) <= width - Metrics.Button
          .words * 2
    }
    let tall = night ? Metrics.HalfAsleep.button : Metrics.Button.height
    let stacked = arranged.sideBySide ? max(0, buttons.count - 2) : max(0, buttons.count - 1)
    return Closing.Drawn(
      beforeButtons: buttons.isEmpty ? 0 : above(page, arranged) + overButtons,
      buttonsApart: stacked,
      underTitle: titled && page.lead != nil && !arranged.leadLast
        ? Metrics.Gap.aThingAndItsWords : nil,
      beforeParts: titled || page.lead != nil ? first : nil,
      wordsSpare: Double(words.count) * (tall - Metrics.tap),
      bottomMargin: margin)
  }
}
