import Foundation
import Promises

/// What's shared of a window: the view and its sky at one made-up evening. Nothing here comes from
/// the person or the clock, so a picture can't say whether anyone is awake, or where they are.
public enum ShareCut {
  /// In points, drawn at `scale`. Short enough that no ground is laid over the view for buttons.
  public static let width = 324.0
  public static let height = 576.0
  public static let pixelWidth = 1080
  public static let pixelHeight = 1920
  /// The horizon two thirds of the way down, where the page's drawing has it.
  public static var placement: Placement {
    Placement(width: width, height: height, horizon: height * 0.68)
  }
  public static var scale: Double { Double(pixelWidth) / width }

  public static let framesPerSecond = Int(Tuning.framesPerSecond)
  public static let frames = 6 * framesPerSecond

  public static func fileName(film: Bool) -> String {
    film ? "shared-window.mp4" : "shared-window.png"
  }

  /// An evening in June at 20:00, far from any lock a person has, under nobody's sky.
  private static let evening = Date(timeIntervalSince1970: 1_750_017_600)
  private static let sky = SkyPlace(
    city: "", latitude: 45, longitude: 0, timeZone: "GMT", snowyWinters: false, corrected: false)

  public static func date(ofFrame frame: Int) -> Date {
    evening.addingTimeInterval(Double(frame) / Double(framesPerSecond))
  }

  public static func facts(_ window: WindowID, film: Bool) -> WindowFacts {
    // Near enough that the sky is deep and the light is low, on its way behind the land.
    let lock = evening.addingTimeInterval(75 * 60)
    return WindowFacts(
      window: window, now: evening,
      span: Span(lock: lock, unlock: lock.addingTimeInterval(8 * 3600)), sky: sky, moves: film)
  }

  /// What to make, in order, until one is made: a film that can't be becomes the picture, so a tap
  /// is never left with nothing. A film is a lot of drawing, so Low Power goes straight to it.
  public static func tries(film: Bool, lowPower: Bool) -> [Bool] {
    film && !lowPower ? [true, false] : [false]
  }
}
