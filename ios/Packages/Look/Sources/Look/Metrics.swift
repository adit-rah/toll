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
    public static let wide = 24.0
    public static let clear = 28.0
    public static let far = 32.0
    public static let further = 40.0
    public static let group = 48.0
  }

  /// The gaps of the parts and pages not yet measured from letter to letter. `Look.Gap` is the one to
  /// use, and this goes with the last of them.
  public enum Gap {
    public static let choices = Space.close
    public static let aThingAndItsWords = Space.near
    public static let stackedButtons = Space.near
    public static let twoCards = Space.medium
    public static let betweenGroups = Space.group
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
    public static let card = 16.0
    public static let button = 16.0
    /// What's smaller than a card: the sign of a stepper, a window to choose, the bar of an evening.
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
    /// Inside a card it's lower.
    public static let inCard = 48.0
    /// The lowest one ends this far from the bottom.
    public static let bottom = 34.0
    /// Its working sign, from the edge.
    public static let inside = 14.0
  }

  public enum Card {
    public static let inside = 16.0
    public static let line = 1.0
    public static let chosenLine = 2.0
  }

  public enum Row {
    public static let oneLine = 52.0
    public static let twoLines = 72.0
    public static let atNight = 84.0
    /// What's coming, on Tonight.
    public static let coming = 48.0
    /// The part of a row that's empty over and under its words, where a gap begins.
    public static let empty = 20.0
    public static let emptyAtNight = 22.0
    public static let aboveAndBelow = 13.0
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
    public static let choice = 84.0
    public static let fadeAfterSeconds = 30.0
  }

  /// Where words begin and end, from an edge to the letters.
  public enum Edge {
    /// Under the clock, the first words of a page, and of one under a way back or a street.
    public static let top = 17.0
    public static let underWayBack = 65.0
    /// Never nearer the top of the screen than this.
    public static let topOnSmall = 56.0
    /// The last thing, from the bottom of the screen, when it's a button and when it's plain words.
    public static let button = 34.0
    public static let words = 38.0
    /// A phone with a Home button has no bar there to keep clear of.
    public static let lessWithoutBar = 18.0
  }

  /// The view over the land.
  public enum View {
    /// The skyline is this far over the land's first words when the near house is drawn, which takes
    /// `houseNeeds` over it. Otherwise it's lower.
    public static let skyline = 144.0
    public static let houseNeeds = 215.0
    public static let skylineAlone = 66.0
    /// Where Tonight's land begins, from the bottom, whatever it says, so the view never moves.
    public static let tonight = 313.0
    public static let tonightOnSmall = 289.0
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

  /// The one light.
  public enum Light {
    public static let width = 36.0
    public static let height = 73.8
    public static let corner = 6.0
    /// Where it sits, as a share of the width.
    public static let center = 0.8
  }

  /// A friend's window in the app and the widgets.
  public enum Friend {
    public static let width = 163.0
    public static let height = 184.0
    public static let between = 16.0
    public static let underEachRow = 24.0
    public static let corner = 4.0
    public static let horizon = 0.68
  }
}
