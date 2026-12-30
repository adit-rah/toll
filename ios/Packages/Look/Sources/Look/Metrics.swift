import Foundation

/// Sizes and gaps, in points on a 390 by 844 screen.
public enum Metrics {
  public static let margin = 24.0
  public static let widgetMargin = 16.0
  /// Nothing that can be tapped is smaller, either way.
  public static let tap = 44.0

  /// Space says what belongs together.
  public enum Gap {
    public static let choices = 8.0
    public static let aThingAndItsWords = 12.0
    public static let stackedButtons = 12.0
    public static let titleToList = 16.0
    public static let twoCards = 16.0
    public static let wordsToWhatTheyIntroduce = 28.0
    public static let betweenListsWithRows = 32.0
    public static let betweenGroups = 48.0
    /// Notes about a list sit this far below it.
    public static let listToNote = 12.0
    /// Tonight's list or button ends this far above the tabs.
    public static let aboveTabs = 32.0
  }

  public enum Button {
    public static let height = 56.0
    public static let corner = 16.0
    /// The lowest one ends this far from the bottom.
    public static let bottom = 34.0
    public static let secondLine = 1.0
    /// Its working sign, from the edge.
    public static let inside = 14.0
  }

  public enum Card {
    public static let corner = 16.0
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
    public static let corner = 10.0
    public static let inside = 3.0
  }

  /// After the lock, bigger and lower.
  public enum HalfAsleep {
    public static let button = 64.0
    public static let choice = 84.0
    public static let highestChoice = 390.0
    public static let fadeAfterSeconds = 30.0
  }

  /// Where the fixed parts of the four layouts sit.
  public enum Page {
    public static let pictureAbove = 309.0
    public static let headlineUnderPicture = 341.0
    public static let listHeadline = 104.0
    public static let wordsOnPicture = 64.0
    public static let tabs = 776.0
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
    public static let centerOnTheRainyStreet = 0.6
  }

  /// A friend's window in the app and the widgets.
  public enum Friend {
    public static let width = 163.0
    public static let height = 184.0
    public static let between = 16.0
    public static let underEachRow = 24.0
    public static let frameShare = 0.034
    public static let thinnestFrame = 3.0
    public static let corner = 4.0
    public static let horizon = 0.68
  }
}
