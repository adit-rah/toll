import Foundation

/// Sizes and gaps, in points on a 390 by 844 screen.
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

  /// Space says what belongs together. Where a gap has a name for its job, that's the one to use.
  public enum Gap {
    public static let choices = Space.close
    public static let aThingAndItsWords = Space.near
    public static let stackedButtons = Space.near
    public static let twoCards = Space.medium
    public static let wordsToWhatTheyIntroduce = Space.clear
    public static let betweenGroups = Space.group
    /// Tonight's list or button ends this far above the tabs.
    public static let aboveTabs = Space.far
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
    public static let aboveAndBelow = 13.0
    public static let line = 1.0
    /// From one thing in it to the next.
    public static let between = 12.0
    /// The column of the times, at the usual size of text.
    public static let time = 84.0
  }

  public enum Switch {
    public static let width = 52.0
    public static let height = 32.0
    public static let aroundKnob = 3.0
    /// The tick in the knob, which doesn't grow, as the switch doesn't.
    public static let tick = 13.0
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

  /// Where the fixed parts of the four layouts sit.
  public enum Page {
    public static let overWayOut = 5.0
    /// The arrow or the cross, with the room over and under it.
    public static let wayOut = overWayOut + tap + Space.close
    public static let pictureAbove = 309.0
    /// The picture fades into the near land over this.
    public static let pictureFade = 90.0
  }

  /// The one light.
  public enum Light {
    public static let width = 30.0
    public static let height = 62.0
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
