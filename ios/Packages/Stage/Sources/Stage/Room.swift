#if canImport(SwiftUI)
  import Look
  import Promises
  import StageRules
  import SwiftUI

  /// The sizes of the phone and the words, which decide where everything goes.
  struct Room {
    let width: Double
    let height: Double
    let safeTop: Double
    let safeBottom: Double
    let text: TextSize

    var between: Double { width - Metrics.margin * 2 }
    var screen: Double { height + safeTop + safeBottom }

    func pictureHeight(_ page: Page) -> Double {
      if page.layout == .list { return 0 }
      // Awake at night and on paper there's only the color of the page.
      if text.dropsPicture || page.light != .usual { return 0 }
      return page.layout == .above ? Fit.pictureHeight(screen: screen, text) : screen
    }
  }

  /// Where the page on show put its words, in the screen's points.
  struct SkyFrames: Equatable {
    var words: CGRect?
    var anchoredTop: Double?
  }
#endif
