/// Where a picture is going: its size, and where the page puts its horizon and its words.
public struct Placement: Sendable, Equatable {
  public enum Style: Sendable, Equatable {
    /// A page of the app: the land continues down under the lists and buttons.
    case screen
    /// A Home Screen or StandBy widget: the same picture, cropped above the horizon.
    case widget
    /// Shapes only, for a tinted or clear Home Screen. iPhone picks the color.
    case oneColor
  }

  public var width: Double
  public var height: Double
  public var style: Style
  /// Points from the top to where the land or water begins. Nil for the usual place.
  public var horizon: Double?
  /// The boxes the words are in. The light and the stars stay out of them, and roofs come down.
  public var words: [Box]
  /// The boxes the buttons are in. The near ground comes up dark behind them.
  public var buttons: [Box]
  /// How far a finger has drawn the light down from where it hangs, from 0 to 1, out of sight.
  public var pull: Double
  /// The light's top is never above this, so it stays out from under the status bar.
  public var clearTop = 0.0

  public init(
    width: Double, height: Double, style: Style = .screen, horizon: Double? = nil,
    words: [Box] = [], buttons: [Box] = [], pull: Double = 0
  ) {
    self.width = width
    self.height = height
    self.style = style
    self.horizon = horizon
    self.words = words
    self.buttons = buttons
    self.pull = pull
  }
}

/// The sizes everything in one picture shares.
struct Stage {
  var width: Double
  var height: Double
  var horizon: Double
  /// What points in a window file are multiplied by.
  var scale: Double
  var lightX: Double
  var lightWidth: Double
  /// The highest the light's top may be.
  var ceiling: Double
  /// Where the words end, if there are any.
  var clear: Double?

  var lightHeight: Double { lightWidth * Tuning.lightHeightPerWidth }
  var tall: Bool { height >= 190 }

  init(_ placement: Placement, spec: WindowSpec) {
    let (w, h) = (placement.width, placement.height)
    let full = h >= 600
    let wide = w > h * 1.6 && h < 250
    let wordsEnd = placement.words.map(\.maxY).max() ?? 0

    var horizon: Double
    if let given = placement.horizon {
      horizon = given
    } else if full {
      horizon = h * 0.5
    } else if h > 330 {
      horizon = max(wordsEnd + 80, 200)
    } else if h >= 250 {
      horizon = h - 92
    } else {
      horizon = h - 24 - (w > 300 ? 6 : 0)
    }
    if full {
      horizon = min(max(horizon, wordsEnd + 104), h - 300)
    } else if h >= 250, placement.horizon == nil {
      horizon = max(min(horizon, h - 90), wordsEnd + 60)
    }

    self.width = w
    self.height = h
    self.horizon = horizon
    scale = h < 200 ? 0.42 : h < 400 ? 0.72 : 1
    lightWidth = h < 200 ? 15 : h < 400 ? 26 : 30
    let chosen = spec.lightX
    lightX = w * (chosen < 0.7 || full ? chosen : wide ? 0.83 : 0.78)
    clear = placement.words.isEmpty ? nil : wordsEnd + 8

    var ceiling = full ? wordsEnd + 12 : h >= 250 ? max(16, min(wordsEnd + 6, horizon - 70)) : 14
    if full, !placement.words.isEmpty, wordsEnd > horizon - 120 { ceiling = wordsEnd + 8 }
    // The light may sit beside short words, never behind them.
    if !placement.words.isEmpty {
      let left = lightX - lightWidth / 2 - Tuning.besideWords
      let beside = placement.words.filter { $0.maxX > left }.map(\.maxY).max()
      ceiling = beside.map { $0 + 22 } ?? (full ? 64 : h >= 250 ? 34 : 14)
    }
    self.ceiling = max(ceiling, placement.clearTop)
    // With large text the words reach down, and the land moves down to leave the light its way.
    if full, placement.horizon == nil, !placement.words.isEmpty {
      let wanted = self.ceiling + lightHeight * 1.25 + 24
      self.horizon = max(self.horizon, min(wanted, h - 120))
    }
  }
}
