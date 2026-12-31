/// Where a picture is going: its size, and where the page's own words are.
public struct Placement: Sendable, Equatable {
  public enum Style: Sendable, Equatable {
    /// A page of the app: the land turns into the ground the page's words stand on.
    case screen
    /// A widget or a small picture: the same view, ending at its own edge.
    case widget
    /// Shapes only, for a tinted or clear Home Screen. iPhone picks the color.
    case oneColor
  }

  public enum Light: Sendable, Equatable {
    /// Where the hour has it.
    case clock
    case none
    /// Its top this many of its own heights above the skyline, whatever the hour.
    case standing(Double)
    /// In a small picture that isn't about the hour: this share of the way down from the top.
    case hanging(Double)

    var isFixed: Bool { self != .clock && self != .none }
  }

  /// Where the light hangs in a small picture of a view, whatever the hour is.
  public static let smallLight = 0.25

  public var width: Double
  public var height: Double
  public var style: Style
  /// Points from the top to where the first word on the land begins. The skyline, the land's edge
  /// and the light all follow from it.
  public var land: Double?
  /// The home screen: the view stands in one place there, with the most room for the light.
  public var home: Bool
  public var light: Light
  /// How far the evening has gone here, from 0 to 1. Nil is by the clock.
  public var evening: Double?
  /// It draws the night after a lock, whatever the time is.
  public var night: Bool
  /// Points from the top to where the land or water begins, for a picture with no words on its land.
  public var horizon: Double?
  /// The boxes of the words in the sky. The light and everything small keeps out of them.
  public var words: [Box]
  /// The boxes the buttons are in. The near ground comes up dark behind them.
  public var buttons: [Box]
  /// In a small picture: how far the light's right side may stand from the right edge, where
  /// that's further right than the window has it. Nil leaves it where the window has it. With it,
  /// the moon isn't drawn where the words are.
  public var lightMargin: Double?

  public init(
    width: Double, height: Double, style: Style = .screen, land: Double? = nil, home: Bool = false,
    light: Light = .clock, evening: Double? = nil, night: Bool = false,
    horizon: Double? = nil, words: [Box] = [], buttons: [Box] = [], lightMargin: Double? = nil
  ) {
    self.width = width
    self.height = height
    self.style = style
    self.land = land
    self.home = home
    self.light = light
    self.evening = evening
    self.night = night
    self.horizon = horizon
    self.words = words
    self.buttons = buttons
    self.lightMargin = lightMargin
  }

  /// A page, and not a widget or a small picture.
  var isPage: Bool { style == .screen && (land != nil || height >= 500) }
}
