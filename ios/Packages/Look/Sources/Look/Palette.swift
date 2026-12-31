import Foundation

/// Every color, named by its job and never by its hue.
public enum Colors {
  public static let text = RGB(0xf3f6ff)
  public static let mainButton = RGB(0xf3f6ff)
  public static let onMainButton = RGB(0x0b0e1f)
  public static let textOnDaySky = RGB(0x141a33)
  /// The launch screen's own ground, which stays until the first page is there. The app's color set
  /// for it says the same.
  public static let launchGround = RGB(0x131210)
  public static let listPage = RGB(0x0d1122)
  /// What the darkest land is mixed toward until the words on it read.
  static let darkest = RGB(0x0b0f22)
  /// What a page fades to when it's left alone in the night.
  public static let leftAlone = RGB(0x030208)
  /// A widget in the night.
  public static let awakeText = RGB(0xdcae87)
  public static let paperPage = RGB(0xffffff)
  public static let paperSecondText = RGB(0x4d5470)
  /// Chart marks. Circles and squares too, so the shape tells them apart.
  public static let dataFirst = RGB(0xf2a55e)
  public static let dataSecond = RGB(0x9093f2)
  /// The one filled card: the driving warning.
  public static let warning = RGB(0xffc88f)
  /// An outline and its words, never a fill.
  public static let delete = RGB(0xffab9d)

  /// The frames of friends' windows, as the windows draw them, for choosing one.
  public static let frameNight = RGB(0x2f3750)
  public static let frameWhite = RGB(0xdfe5f2)
  public static let frameWood = RGB(0x9a7450)
  public static let frameBlue = RGB(0x5876b8)
  public static let frameRed = RGB(0x9c4a40)
  public static let frameGreen = RGB(0x4d7564)

  public static let secondButtonLineAlpha = 0.33
}

/// The colors a page is drawn in: those of the hour, on one ground. Every part of a page takes its
/// colors from here, so words, lines and blocks belong to the same light.
public struct Palette: Sendable, Hashable {
  /// The page itself. Under a view it's the view's own near land.
  public let ground: RGB
  public let text: RGB
  /// Second lines, values, notes and arrows: names stay the brighter.
  public let secondText: RGB
  /// Between two rows.
  public let line: RGB
  /// A quiet block: an answer, a second button, the chosen tab.
  public let block: RGB
  public let mainButton: RGB
  public let onMainButton: RGB
  /// Around what isn't a block yet.
  public let outline: RGB
  /// The top of a page with no view.
  public let air: RGB

  /// `land` is the view's near land. It gets darker where the words on it wouldn't read. Without one
  /// it's the hour's own ground, the same in every view.
  public init(_ hour: Hour, land: RGB? = nil) {
    self.init(
      ground: land.map { Palette.ground($0, hour) } ?? hour.ground, text: hour.text,
      second: hour.secondText, line: hour.line, block: hour.block, mainButton: hour.mainButton,
      onMainButton: hour.onMainButton, air: hour.sky)
  }

  private init(
    ground: RGB, text: RGB, second: RGB, line: RGB, block: RGB, mainButton: RGB, onMainButton: RGB,
    air: RGB
  ) {
    (self.ground, self.text, secondText) = (ground, text, second)
    (self.line, self.block) = (line, block)
    (self.mainButton, self.onMainButton) = (mainButton, onMainButton)
    outline = text.opacity(0.27)
    self.air = air
  }

  /// The bar of tabs. Solid, so what's behind it never shows through its words.
  public var bar: RGB { Palette.bar(on: ground) }

  private static func bar(on ground: RGB) -> RGB { ground.mixed(Colors.text, 0.09) }

  /// The near land of a view, dark enough for the quietest words on the lightest thing that stands on
  /// it: the chosen tab. The window fades its land into this same color. The hour's own ground stays as
  /// it is, because the hour's words were chosen on it.
  public static func ground(_ land: RGB, _ hour: Hour) -> RGB {
    if land.isAbout(hour.ground) { return land }
    let steps = stride(from: 0.0, through: 0.75, by: 0.05).lazy.map {
      land.mixed(Colors.darkest, $0)
    }
    return steps.first {
      hour.secondText.contrast(on: hour.block.over(bar(on: $0))) >= Contrast.quietest
    } ?? land.mixed(Colors.darkest, 0.75)
  }

  /// Notes for a doctor, because they get printed.
  public static let paper = Palette(
    ground: Colors.paperPage, text: Colors.onMainButton, second: Colors.paperSecondText,
    line: Colors.onMainButton.opacity(0.18), block: Colors.onMainButton.opacity(0.08),
    mainButton: Colors.onMainButton, onMainButton: Colors.text,
    air: Colors.paperPage)

  /// Words on a sky: whichever of the two day-and-evening inks reads better on it. Most day skies take
  /// the dark ink, and a window whose sky stays dark by day takes the light one.
  public static func ink(onSky sky: RGB) -> RGB {
    [Colors.textOnDaySky, Colors.text].max { $0.contrast(on: sky) < $1.contrast(on: sky) }
      ?? Colors.text
  }
}
