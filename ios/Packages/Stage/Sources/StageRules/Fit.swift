import Foundation
import Look
import Promises

public enum ChoiceMark: Equatable, Sendable {
  /// One of several answers: a box, ticked or not.
  case box(Bool)
  /// The one answer.
  case tick
}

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
        Array(repeating: "11:30 pm", count: count), size: TypeStyle.number.size,
        inside: Metrics.Card.inside, gap: Metrics.Gap.choices, width: width, text)
  }

  public static func stackSegments(_ names: [String], width: Double, _ text: TextSize) -> Bool {
    !fitsInARow(names, size: TypeStyle.small.size, inside: 8, gap: 0, width: width, text)
  }

  public static func stackPair(_ labels: [String], width: Double, _ text: TextSize) -> Bool {
    !fitsInARow(
      labels, size: TypeStyle.button.size, inside: 12, gap: Metrics.Gap.stackedButtons,
      width: width, text)
  }

  /// A row's time goes above its name from the first accessibility size.
  public static func timeAboveName(_ text: TextSize) -> Bool { text.isAccessibility }

  /// The picture above a question. It gives up height first, for a small phone or large words.
  public static func pictureHeight(screen: Double, _ text: TextSize) -> Double {
    if text.dropsPicture { return 0 }
    if text.isAccessibility { return StageNumbers.pictureStrip }
    let lost = max(0, StageNumbers.drawnHeight - screen)
    let grown = (text.scale - 1) * Metrics.Page.pictureAbove / 2
    return max(
      StageNumbers.smallestPicture, Metrics.Page.pictureAbove - lost - max(0, grown))
  }

  /// Whether a page is about a window, so that it's drawn under the words where it can't be behind
  /// them.
  public static func isAboutWindow(_ page: Page) -> Bool {
    guard page.layout == .whole, page.light == .usual, case .window = page.picture else {
      return false
    }
    return true
  }

  /// How tall that window is, from what the words and buttons leave. Nil when there's really no room.
  public static func windowInRoom(_ left: Double) -> Double? {
    let tall = left - Metrics.Gap.aThingAndItsWords * 2
    return tall >= StageNumbers.smallestWindow ? tall : nil
  }

  /// A widget shown as a sample. On a short screen it's lower, so the page around it still fits.
  public static func sampleHeight(screen: Double) -> Double {
    screen < StageNumbers.shortScreen ? StageNumbers.shortSample : StageNumbers.sample
  }

  /// Whether a widget's second line is only a time. It's what people look for, so it's the large one,
  /// and the line over it is its label.
  public static func isTime(_ detail: Phrase) -> Bool {
    detail.text.wholeMatch(of: /\d{1,2}:\d{2}\s[ap]m|noon|midnight/) != nil
  }

  /// How wide words may be where they sit on the sky, so they never run behind the light.
  /// `lightUnder` is a page whose words take the whole width, and the light hangs below them.
  public static func wordsOnSky(
    screen: Double, lightIsUp: Bool, lightAt share: Double, lightUnder: Bool = false
  ) -> Double {
    let full = screen - Metrics.margin * 2
    guard lightIsUp, !lightUnder else { return full }
    let clear =
      screen * share - Metrics.Light.width / 2 - StageNumbers.clearOfTheLight - Metrics.margin
    return min(full, clear)
  }

  /// On Friends four windows are to be whole above the tabs: the first row sits about 20 points under
  /// the title, and no further.
  public static func closerUnderTitle(_ page: Page) -> Double {
    page.tab == .friends ? 2 : 0
  }

  /// The first screen anyone sees: a moment with fine print. Its words aren't squeezed by the light.
  public static func lightHangsUnder(_ page: Page) -> Bool {
    page.layout == .whole && page.finePrint != nil
  }

  /// Whether a row's end takes room. A value that isn't there leaves no gap behind.
  public static func hasEnd(_ end: Row.End) -> Bool {
    switch end {
    case .nothing(let value): value != nil
    case .opens(let value): value != nil
    case .toggle: false
    case .tick, .apps, .button: true
    }
  }

  /// How wide words may be on a widget's card: they end before its light.
  public static func wordsOnCard(width: Double, lightAt share: Double) -> Double {
    width * share - Metrics.Light.width / 2 - StageNumbers.clearOfTheLight
      - Metrics.widgetMargin
  }

  /// Under the lowest button. Everything is measured from the safe bottom.
  public static func bottomPadding(safeBottom: Double) -> Double {
    safeBottom >= StageNumbers.drawnSafeBottom ? 0 : StageNumbers.bottomWithoutBar
  }

  /// Whether the buttons under a list of choices may stay put: only while the whole list shows above
  /// them. A button that ends the page, in sight before its choices are, gets tapped unread. Until
  /// everything has been measured they go in the page, after the last choice.
  public static func buttonsStay(list: Double, buttons: Double, room: Double) -> Bool {
    list > 0 && buttons > 0 && list + buttons <= room
  }

  /// What a row that's chosen from shows. A line or a color alone never says which is chosen, at any
  /// size of text. A tick stands beside the words; a box goes above them where there's no room beside.
  public static func mark(many: Bool, chosen: Bool) -> ChoiceMark? {
    if many { return .box(chosen) }
    return chosen ? .tick : nil
  }

  /// Whether what scrolls ends in a fade: whenever any of it is past the edge.
  public static func fades(below: Double) -> Bool { below > 1 }

  /// How far the count comes back toward the mark before it, so the gap looks the same after each.
  public static func stepPull(_ way: Page.WayOut) -> Double {
    if case .back = way { StageNumbers.stepPull } else { StageNumbers.stepPullAfterClose }
  }

  /// The tick in a box of this side, with room around it.
  public static func tick(in side: Double) -> Double { side * StageNumbers.tickShare }

  /// The least room between the words on Tonight's kind of page and what's under them. A list too
  /// long for the page starts lower, so the land shows under the words before the list covers it.
  /// `content` is everything that would be there with the usual gap.
  public static func gapAboveList(
    content: Double, room: Double, _ layout: Page.Layout, _ text: TextSize
  )
    -> Double
  {
    let long = room > 0 && content > room && layout == .home && !text.isAccessibility
    return long ? StageNumbers.landUnderWords : Metrics.Gap.wordsToWhatTheyIntroduce
  }

  public static func listNeedsGround(wordsEnd: Double, listTop: Double) -> Bool {
    listTop - wordsEnd < StageNumbers.clearSkyUnderWords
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
