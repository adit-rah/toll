import Promises

/// Every number of the stage that can be adjusted. Sizes and gaps of the look live in `Look`.
public enum StageNumbers {
  // How long each movement lasts, in seconds.
  // Moving between pages is something people wait for, so it's as short as it can be and still be seen.
  public static let tilt = 0.22
  public static let step = 0.2
  /// How much of those is the old words going. The new ones have the rest.
  public static let wordsLeave = 0.35
  public static let set = 0.9
  public static let rise = 1.2
  public static let push = 0.3
  public static let dim = 0.25
  public static let open = 0.3
  /// What every movement becomes with Reduce Motion, and what replaces a slide after the lock.
  public static let fade = 0.3

  /// A lock this many seconds old is still seen happening.
  public static let setStillFresh = 120.0
  /// Daylight comes up on a first look in these hours, this soon after the unlock.
  public static let morningFromHour = 4
  public static let morningUntilHour = 12
  public static let riseStillFresh = 6.0 * 3600
  /// What holds an app's place where iPhone can't draw its icon.
  public static let standInIcons = [
    "message.fill", "play.rectangle.fill", "camera.fill", "gamecontroller.fill", "music.note",
    "cart.fill",
  ]
  public static let standInGlyph = 13.0
  /// How much darker the screens are after the dim-lights time, and the longest it can last.
  public static let dimShade = 0.22
  public static let dimAtMost = 8.0 * 3600
  /// How long a finger holds the picture before Windows opens.
  public static let holdPicture = 0.5
  /// How far that finger may stray, in points, and still count as held.
  public static let holdSlack = 10.0

  /// How long after the unlock the window is still given that night. The window's own ease takes it.
  public static let wakeMinutes = 30.0
  /// On the home screen the land begins this far above what hangs from the bottom.
  public static let landAboveList = 144.0

  /// With less sky than this between the words and the list, the window's land can't get below the
  /// list's top, so the list brings its own ground.
  public static let clearSkyUnderWords = 180.0
  public static let groundFade = 48.0
  /// What a long list leaves between the last word and its first row, for the rooftops.
  public static let landUnderWords = 120.0

  /// The bars of the listening waveform, as drawn.
  public static let waveform: [Double] = [
    8, 14, 22, 32, 26, 40, 52, 46, 56, 60, 44, 34, 40, 50, 38, 26, 30, 18, 12, 8,
  ]

  // What a control does under a finger, in seconds.
  /// How much of a control shows while it's pressed, and how long that takes to go.
  public static let pressed = 0.6
  public static let pressedGoes = 0.15

  /// How long the very same tap is held while what it asked for is still under way.
  public static let sameTapWaits = 5.0
  /// Sooner than this nobody sees that a button is still at it, so it doesn't say so.
  public static let atWorkShows = 0.15

  /// A page that's standing still is drawn again this often.
  public static let redraw = 20.0
  /// Over a friend's daytime window at night.
  public static let nightShade = 0.6

  /// The second half of a double tap comes down this soon after the first, and this near to it in points.
  public static let doubleTap = 0.3
  public static let doubleTapStrays = 30.0
  /// Sooner than this after a control took its place, a finger was already on its way to another.
  public static let slidUnder = 0.25
  /// A page takes this long to be on show, and a finger that dragged one to have let go of everything.
  public static let settles = 0.25
  /// How far the step, such as "2 of 8", moves back toward its arrow.
  public static let stepPull = 28.0
  /// The cross is wider than the arrow, so the count stands further off.
  public static let stepPullAfterClose = 19.0
  /// A button that can't do anything just now.
  public static let unavailable = 0.35
  /// Where the light hangs on a widget's card, as a share of the width.
  public static let lightOnCard = 0.78
  /// How much of its box a tick fills.
  public static let tickShare = 0.6
  /// The tick in a switch's knob, which doesn't grow, as the switch doesn't.
  public static let knobTick = 13.0
  /// The end of the id of the tap that's never held back once it's on a page.
  public static let urgent = "urgent"
  /// Past this many points, letting go locks.
  public static let dragToLock = 80.0

  /// The middle of a question's first answer is never higher than this above the safe bottom.
  public static let highestAnswer = 585.0
  /// After the lock the lowest button ends this far above the safe bottom.
  public static let nightGap = 56.0

  // The drag to the right that goes back.
  /// It's told from a tap and a scroll after this many points. iPhone asks after about 10, in any
  /// direction,
  public static let dragBackBegins = 6.0
  /// when it's this many times more across than down.
  public static let dragBackSlant = 2.0
  /// Letting go past this share of the width leaves the page,
  public static let dragBackShare = 1.0 / 3
  /// or sooner in a quick drag of at least this many points, at this many a second.
  public static let dragBackShortest = 60.0
  public static let dragBackFlick = 500.0
  /// Going left faster than this, the finger has changed its mind.
  public static let dragBackTurned = 50.0

  /// Words on a picture are dark from this hour to that one, by the clock of the place.
  public static let dayFromHour = 7
  public static let dayUntilHour = 17

  /// The picture under a question never gets shorter than this before it goes.
  public static let smallestPicture = 120.0
  /// The least room under a page's words that a window is still worth drawing in.
  public static let smallestWindow = 64.0
  /// The picture at the first accessibility sizes.
  public static let pictureStrip = 96.0
  /// The screen the sizes are drawn on.
  public static let drawnHeight = 844.0
  /// A screen under this has no room to spare. Of the iPhones, only the smallest is.
  public static let shortScreen = 700.0
  /// A widget on a page, as tall as it is on the Home Screen, and on a short screen.
  public static let sample = 158.0
  public static let shortSample = 112.0
  public static let drawnSafeBottom = 34.0
  /// Under the lowest button on a phone with no bar of its own at the bottom.
  public static let bottomWithoutBar = 16.0
  /// What the margin may come down to on a page that's a little too tall.
  public static let leastBottomMargin = 8.0
  /// The least size a word too wide for its place comes down to.
  public static let leastForALongWord = TextSize.large
  /// Letters from which a word is measured at the largest sizes, and a number at any size.
  public static let longWord = 7
  public static let longNumber = 11
  /// The first words start this far under the safe top.
  public static let topInset = 17.0
  public static let wayOutTop = 5.0
  /// Words keep this far from the light.
  public static let clearOfTheLight = 7.0
  /// The last line of a list that scrolls fades over this.
  public static let scrollFade = 40.0
  /// What the fade leaves at the edge, so the cut line is seen to be cut.
  public static let fadeLeaves = 0.35
  /// This far either side of a line's middle, in lines, is through its letters.
  public static let throughALine = 0.2
  /// The furthest the edge is raised to reach a line. With the usual room over a button it leaves an
  /// empty strip of no more than about 24 points.
  public static let mostLift = 12.0
  /// At large text: the most of a control or a picture that has to show for a cut to be seen, the
  /// furthest the edge is raised to find one, and how much of a wheel's top and bottom is blank.
  public static let mostNeeded = 40.0
  public static let mostLiftAtLargeText = 200.0
  public static let wheelBlank = 40.0
  /// What's read last keeps this far over the buttons while anything else on the page can give.
  public static let leastOverButtons = 16.0
  /// Seconds under which two presses of − or + are one hold, and how many before it moves faster.
  public static let heldGap = 0.17
  public static let heldBeforeFaster = 6
  public static let heldBeforeFastest = 18
}
