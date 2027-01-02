import Foundation

/// Sizes and gaps, in points on a screen 393 by 852.
public enum Metrics {
  public static let margin = 24.0
  public static let widgetMargin = 16.0
  /// Nothing that can be tapped is smaller, either way.
  public static let tap = 44.0

  /// Every gap is one of these steps, so changing one changes it wherever it's used.
  public enum Space {
    /// Between the lines of one thing.
    public static let hair = 2.0
    public static let tight = 4.0
    /// Between a small sign and its word.
    public static let snug = 6.0
    public static let close = 8.0
    public static let near = 12.0
    public static let medium = 16.0
    public static let apart = 20.0
    public static let clear = 28.0
    public static let far = 32.0
    public static let further = 40.0
    public static let group = 48.0
  }

  /// What does something at once, with no arrow: an answer, or a second button. One quiet fill.
  public enum Block {
    public static let height = 72.0
    public static let atNight = 84.0
    public static let corner = 16.0
    public static let inside = 20.0
  }

  /// How round things are.
  public enum Corner {
    public static let button = 16.0
    /// What's smaller than a block: the sign of a stepper, a window to choose, the bar of an evening.
    public static let control = 12.0
    /// A segment, and the button at the end of a row.
    public static let small = 10.0
    /// A window shown large.
    public static let picture = 20.0
  }

  public enum Button {
    public static let height = 56.0
    /// Either side of its words.
    public static let words = 12.0
    /// Its working sign, from the edge.
    public static let inside = 14.0
  }

  /// Around a picture to choose from.
  public static let outline = 1.0

  public enum Row {
    public static let oneLine = 52.0
    public static let twoLines = 72.0
    public static let atNight = 84.0
    /// What's coming, on Tonight.
    public static let coming = 48.0
    /// The part of a row that's empty over and under its words, where a gap begins.
    public static let emptyAtNight = 22.0
    public static let line = 1.0
    /// From one thing in it to the next.
    public static let between = 12.0
    /// The column of the times, at the usual size of text, and Tonight's.
    public static let time = 90.0
    public static let comingTime = 92.0
    /// The arrow at the end, and the phone, the bubble or the arrow out.
    public static let arrow = (width: 8.0, height: 14.0)
    public static let sign = 20.0
  }

  public enum Switch {
    public static let width = 52.0
    public static let height = 32.0
    public static let aroundKnob = 3.0
    /// The tick in the knob, which doesn't grow, as the switch doesn't.
    public static let tick = 13.0
  }

  /// A row someone ticks.
  public enum Tick {
    public static let box = 26.0
    public static let corner = 8.0
    public static let line = 1.5
    public static let tick = 16.0
    /// From the box to the words.
    public static let beside = 14.0
  }

  /// A time or a number with − and + under it.
  public enum Stepper {
    public static let button = 48.0
    public static let corner = 14.0
    public static let between = 8.0
    /// From one of two to the other.
    public static let apart = 24.0
  }

  /// Pictures of apps, in a line of their own or in a row.
  public enum AppIcon {
    public static let large = (size: 44.0, between: 10.0)
    public static let small = (size: 28.0, between: 6.0)
    /// The corner, as a share of the size.
    public static let corner = 0.24
  }

  /// A view to choose.
  public enum ViewChoice {
    public static let width = 107.0
    public static let height = 120.0
    public static let corner = 10.0
    public static let between = 12.0
    public static let chosenLine = 2.5
  }

  /// The bar of tabs.
  public enum Tabs {
    public static let height = 62.0
    /// From the sides and the bottom of the screen, and from the bottom of a phone with a Home button.
    public static let around = 21.0
    public static let aroundSmall = 12.0
    public static let inside = 4.0
    public static let picture = 24.0
    public static let underPicture = 4.0
  }

  public enum Segments {
    public static let inside = 3.0
    /// Either side of a segment's words.
    public static let words = 8.0
  }

  /// After the lock, bigger and lower.
  public enum HalfAsleep {
    public static let button = 64.0
    public static let fadeAfterSeconds = 30.0
  }

  /// Where words begin and end, from an edge to the letters.
  public enum Edge {
    /// Under the clock, the first words of every page read from the top, with a way back or without. On
    /// Tonight they're nearer it, so that its view has the room.
    public static let top = 65.0
    public static let topOnTonight = 41.0
    /// Tonight's on the smallest iPhone, and where the text is large, which needs all the room there is.
    public static let leastTopOnTonight = (small: 36.0, largeText: 17.0)
    /// The last thing, from the bottom of the screen, when it's a button and when it's plain words.
    public static let button = 34.0
    public static let words = 38.0
    /// A phone with a Home button has no bar there to keep clear of.
    public static let lessWithoutBar = 18.0
  }

  /// The view over the land.
  public enum View {
    /// How far the skyline is over the land's first words at the least, with no near house.
    public static let skylineAlone = 66.0
    /// The three heights a page with a view may begin at, from the bottom, and the same on the smallest
    /// iPhone. The view stands on them, so it's as still as they are. The low one is Tonight's.
    public static let high = (usual: 550.0, small: 499.0)
    public static let middle = (usual: 454.0, small: 456.0)
    public static let low = (usual: 313.0, small: 289.0)
    /// Words that need a little more begin so much higher, and their view stays.
    public static let wordsMayRise = 16.0
    /// Under the clock or the way back, kept clear of the light.
    public static let underClock = 5.0
    /// With less sky than this over the skyline it's no view, and the page is one for reading.
    public static let leastSky = 30.0
    /// Between large words, and the least that's still a view.
    public static let amongLargeWords = 388.0
    public static let leastBetween = 160.0
    /// The air over a page for reading, and how much of it shows.
    public static let air = 220.0
    public static let airShows = 0.9
  }

  /// A friend's window in the app and the widgets.
  public enum Friend {
    public static let width = 163.0
    public static let height = 184.0
  }
}
