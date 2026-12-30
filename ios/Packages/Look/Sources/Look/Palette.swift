import Foundation

/// Every color, named by its job and never by its hue.
public enum Colors {
  public static let text = RGB(0xf3f6ff)
  public static let mainButton = RGB(0xf3f6ff)
  public static let onMainButton = RGB(0x0b0e1f)
  public static let textOnDaySky = RGB(0x141a33)
  /// Second lines, values, notes and arrows before the lock: names stay the brighter.
  public static let secondText = RGB(0xb4bad0)
  /// The same on a picture, whose ground can be paler: softer only as far as it still reads.
  public static let pictureSecondText = RGB(0xdde2f1)
  /// The launch screen's own ground, which stays until the first page is there. The app's color set
  /// for it says the same.
  public static let launchGround = RGB(0x131210)
  public static let listPage = RGB(0x0d1122)
  public static let lockedPage = RGB(0x060714)
  public static let lockedText = RGB(0xd5dcf2)
  public static let lockedMainButton = RGB(0xc3cbe6)
  public static let lockedSecondText = RGB(0x8f96ad)
  public static let awakePage = RGB(0x030208)
  public static let awakeText = RGB(0xdcae87)
  public static let awakeSecondText = RGB(0xb08a6a)
  public static let awakeOutline = RGB(0x9a6a48)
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

  public static let rowLineAlpha = 0.14
  public static let cardLineAlpha = 0.27
  public static let secondButtonLineAlpha = 0.33
  public static let paperLineAlpha = 0.18
}

/// The colors of one light level. The clock and the lock choose it; there's no light or dark setting.
public struct Palette: Sendable, Hashable {
  /// Nil where a picture is behind: the window draws the sky and the land.
  public let page: RGB?
  /// On a page, and on the picture's dark land.
  public let text: RGB
  /// On the sky.
  public let textOnSky: RGB
  /// What's read after a name: second lines, values, notes, arrows, hints and what can't be tapped.
  public let secondText: RGB
  /// Nil where nothing is filled.
  public let mainButton: RGB?
  public let onMainButton: RGB
  public let rowLine: RGB
  public let cardLine: RGB
  public let secondButtonLine: RGB
  /// A chosen card's outline, 2 points.
  public let chosenLine: RGB

  private init(
    page: RGB?, text: RGB, second: RGB = Colors.secondText, textOnSky: RGB? = nil,
    mainButton: RGB?,
    onMainButton: RGB = Colors.onMainButton, outline: RGB? = nil, lineAlpha: Double? = nil
  ) {
    self.page = page
    self.text = text
    self.textOnSky = textOnSky ?? text
    secondText = second
    self.mainButton = mainButton
    self.onMainButton = onMainButton
    rowLine = text.opacity(lineAlpha ?? Colors.rowLineAlpha)
    cardLine = outline ?? text.opacity(lineAlpha ?? Colors.cardLineAlpha)
    secondButtonLine = outline ?? text.opacity(lineAlpha ?? Colors.secondButtonLineAlpha)
    chosenLine = text
  }

  /// Morning and day, on a picture.
  public static let day = Palette(
    page: nil, text: Colors.text, second: Colors.pictureSecondText, textOnSky: Colors.textOnDaySky,
    mainButton: Colors.mainButton)
  /// Evening, on a picture.
  public static let evening = Palette(
    page: nil, text: Colors.text, second: Colors.pictureSecondText, mainButton: Colors.mainButton)
  /// Lists, charts and forms, any time before the lock.
  public static let lists = Palette(
    page: Colors.listPage, text: Colors.text, mainButton: Colors.mainButton)
  public static let locked = Palette(
    page: Colors.lockedPage, text: Colors.lockedText, second: Colors.lockedSecondText,
    mainButton: Colors.lockedMainButton)
  /// "I can't sleep": nearly black, amber, outlines only.
  public static let awakeAtNight = Palette(
    page: Colors.awakePage, text: Colors.awakeText, second: Colors.awakeSecondText,
    mainButton: nil, outline: Colors.awakeOutline)
  /// Notes for a doctor, because they get printed.
  public static let paper = Palette(
    page: Colors.paperPage, text: Colors.onMainButton, second: Colors.paperSecondText,
    mainButton: Colors.onMainButton,
    onMainButton: Colors.text, lineAlpha: Colors.paperLineAlpha)

  public static let all = [day, evening, lists, locked, awakeAtNight, paper]

  /// Words on a sky: whichever of the two day-and-evening inks reads better on it. Most day skies take
  /// the dark ink, and a window whose sky stays dark by day takes the light one.
  public static func ink(onSky sky: RGB) -> RGB {
    [Colors.textOnDaySky, Colors.text].max { $0.contrast(on: sky) < $1.contrast(on: sky) }
      ?? Colors.text
  }
}
