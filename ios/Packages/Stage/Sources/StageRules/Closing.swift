import Look
import Promises

/// What a page gives up when it's a little too tall, so nothing is cut by its edge: its gaps first,
/// then the empty room in a button that's only words, then some of the bottom margin. No gap goes
/// under the least one in the design, and nothing that's tapped goes under the touch size.
public struct Closing: Equatable, Sendable {
  /// Off the gap between the last thing on the page and its first button.
  public var beforeButtons = 0.0
  /// Off the gaps from one button to the next.
  public var betweenButtons = 0.0
  /// Off the gap between the title and the sentence under it.
  public var underTitle = 0.0
  /// Off the gap between the title or its sentence and the first part.
  public var beforeParts = 0.0
  /// Off the height of the buttons that are only words, between them.
  public var wordsButtons = 0.0
  public var bottomMargin = 0.0

  public static let none = Closing()

  public var total: Double {
    beforeButtons + betweenButtons + underTitle + beforeParts + wordsButtons + bottomMargin
  }

  /// One page as drawn. Zero or nil where it has no such gap.
  public struct Drawn: Equatable, Sendable {
    public var beforeButtons: Double
    public var buttonsApart: Int
    public var underTitle: Double?
    public var beforeParts: Double?
    /// How much lower its words-only buttons could be, all together.
    public var wordsSpare: Double
    /// The margin under the lowest button, where no home bar has to be kept clear of.
    public var bottomMargin: Double

    public init(
      beforeButtons: Double, buttonsApart: Int, underTitle: Double?, beforeParts: Double?,
      wordsSpare: Double, bottomMargin: Double
    ) {
      self.beforeButtons = beforeButtons
      self.buttonsApart = buttonsApart
      self.underTitle = underTitle
      self.beforeParts = beforeParts
      self.wordsSpare = wordsSpare
      self.bottomMargin = bottomMargin
    }
  }

  /// The smallest of the design's gaps.
  static let least = Metrics.Gap.choices

  /// `over` is how far the page goes past its room. Each thing closes only as far as it's needed,
  /// and it's all or nothing: where all of them can't make the page fit, it stays as drawn and
  /// scrolls, so its edge never looks like its end.
  public static func of(over: Double, _ page: Drawn, _ text: TextSize) -> Closing {
    guard !text.isAccessibility, over > 0 else { return .none }
    var left = over
    func take(_ spare: Double) -> Double {
      let taken = min(left, max(0, spare))
      left -= taken
      return taken
    }
    func gap(_ drawn: Double?, times: Int = 1) -> Double {
      take(((drawn ?? least) - least) * Double(times))
    }
    var closing = Closing()
    closing.beforeButtons = take(page.beforeButtons - StageNumbers.leastOverButtons)
    closing.betweenButtons = gap(Metrics.Gap.stackedButtons, times: page.buttonsApart)
    closing.underTitle = gap(page.underTitle)
    closing.beforeParts = gap(page.beforeParts)
    closing.wordsButtons = take(page.wordsSpare)
    closing.bottomMargin = take(page.bottomMargin - StageNumbers.leastBottomMargin)
    // The last of the room over the buttons, only where the page would scroll otherwise.
    closing.beforeButtons += take(min(page.beforeButtons, StageNumbers.leastOverButtons) - least)
    // Half a point is rounding, not a page that's cut.
    return left < 0.5 ? closing : .none
  }
}
