import Foundation
import Look
import Pages
import Promises

/// Layout decisions that are only arithmetic.
public enum Fit {
  /// The share of its size an average letter takes across.
  static let letter = 0.55

  public static func width(of words: String, size: Double, _ text: TextSize) -> Double {
    Double(words.count) * size * letter * text.scale
  }

  /// Whether boxes of these words, each with `inside` points either side, fit in one line.
  public static func fitsInARow(
    _ words: [String], size: Double, inside: Double, gap: Double, width available: Double,
    _ text: TextSize
  ) -> Bool {
    guard !words.isEmpty else { return true }
    // Boxes in a row are the same width, so the longest decides.
    let widest = words.map { width(of: $0, size: size, text) }.max() ?? 0
    let each = max(Metrics.tap, widest + inside * 2)
    return each * Double(words.count) + gap * Double(words.count - 1) <= available
  }

  /// Two steppers side by side need room for a time each.
  public static func stackSteppers(count: Int, width: Double, _ text: TextSize) -> Bool {
    count > 1
      && !fitsInARow(
        Array(repeating: "11:30 pm", count: count), size: TypeStyle.cardNumber.size,
        inside: Metrics.Card.inside, gap: Metrics.Gap.choices, width: width, text)
  }

  public static func stackSegments(_ names: [String], width: Double, _ text: TextSize) -> Bool {
    !fitsInARow(
      names, size: TypeStyle.small.size, inside: Metrics.Segments.words, gap: 0, width: width, text)
  }

  public static func stackPair(_ labels: [String], width: Double, _ text: TextSize) -> Bool {
    !fitsInARow(
      labels, size: TypeStyle.button.size, inside: Metrics.Button.words,
      gap: Metrics.Gap.stackedButtons,
      width: width, text)
  }

  /// A row's time goes above its name from the first accessibility size.
  public static func timeAboveName(_ text: TextSize) -> Bool { text.isAccessibility }

  /// A widget shown as a sample. On a short screen it's lower, so the page around it still fits.
  public static func sampleHeight(screen: Double) -> Double {
    screen < StageNumbers.shortScreen ? StageNumbers.shortSample : StageNumbers.sample
  }

  /// Whether a row's end takes room. A value that isn't there leaves no gap behind.
  public static func hasEnd(_ end: Row.End) -> Bool {
    switch end {
    case .nothing(let value): value != nil
    case .opens(let value): value != nil
    case .toggle: false
    case .tick, .apps, .button, .leaves: true
    }
  }

  /// How far the count comes back toward the mark before it, so the gap looks the same after each.
  public static func stepPull(_ way: Page.WayOut) -> Double {
    if case .back = way { StageNumbers.stepPull } else { StageNumbers.stepPullAfterClose }
  }

  /// Where a row lands when it's dragged `points` down from place `index`.
  public static func moveTarget(from index: Int, dragged points: Double, row: Double, count: Int)
    -> Int
  {
    guard row > 0, count > 0 else { return index }
    return min(count - 1, max(0, index + Int((points / row).rounded())))
  }

  /// Windows to choose from: a list of them, or so many across when each has a price or a note.
  public static func windowColumns(
    count: Int, anyDetail: Bool, showing: WindowShowing = .auto, _ text: TextSize
  ) -> Int {
    switch showing {
    case .pictures: return 3
    case .grid: return text.isAccessibility ? 1 : 3
    case .tiles: return text.isAccessibility ? 1 : count == 3 ? 3 : 2
    case .auto, .strip:
      if !anyDetail || text.isAccessibility { return 1 }
      return count == 3 ? 3 : 2
    }
  }

  /// In a list that can be put in another order, every row is as tall as the tallest kind.
  public static func rowHeight(twoLines: Bool, arranged: Bool) -> Double {
    twoLines || arranged ? Metrics.Row.twoLines : Metrics.Row.oneLine
  }

  /// Friends' windows are two across, and a list once words are large.
  public static func friendColumns(_ text: TextSize) -> Int { text.isAccessibility ? 1 : 2 }
}
