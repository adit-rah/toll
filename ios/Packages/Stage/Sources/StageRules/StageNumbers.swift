import Promises

/// Every number of the stage that can be adjusted. Sizes and gaps of the look live in `Look`.
public enum StageNumbers {
  // How long each movement lasts, in seconds.
  // Moving between pages is something people wait for, so it's as short as it can be and still be seen.
  public static let tilt = 0.22
  public static let step = 0.2
  /// How much of those is the old words going. The new ones have the rest.
  public static let wordsLeave = 0.35
  /// How long the window plays the light going down, with the air that cools after it, and coming up.
  /// Nothing on the page waits for it.
  public static let lightSets = 6.0
  public static let lightRises = 3.2
  /// Until its first frame has been drawn, and until a page's own picture has: a new drawing is empty for
  /// a moment, up to 0.09 seconds as filmed. What was on show stays that long.
  public static let lightWaits = 0.15
  public static let pictureWaits = 0.1
  /// The least time the words take to come once their view is there.
  public static let wordsComeIn = 0.1
  /// How much shows of words that wait for a sky they can be read on. At none VoiceOver leaves them out.
  public static let unseen = 0.01
  /// How much shows of a page that's drawn before it's seen: too little for any screen to show, and not
  /// nothing, or iPhone might leave it undrawn.
  public static let drawnUnseen = 0.001
  /// How long the view takes to where the next page's words let it stand.
  public static let viewMoves = 0.25
  public static let push = 0.3
  public static let dim = 0.25
  public static let open = 0.3
  /// How large a page that opens is as it begins.
  public static let opensFrom = 0.92
  /// What every movement becomes with Reduce Motion, and what replaces a slide after the lock.
  public static let fade = 0.3

  /// A lock this many seconds old is still seen happening.
  public static let setStillFresh = 120.0
  /// Daylight comes up on a first look in these hours, this soon after the unlock.
  public static let riseFromHour = 4
  public static let riseUntilHour = 12
  public static let riseStillFresh = 6.0 * 3600
  /// The place of a check before a line of words.
  public static let checkInALine = 20.0
  /// What holds an app's place where iPhone can't draw its icon.
  /// Before the made-up names.
  public static let standInSigns = ["message.fill", "map.fill"]
  public static let standInIcons = [
    "message.fill", "play.rectangle.fill", "camera.fill", "gamecontroller.fill", "music.note",
    "cart.fill",
  ]
  /// How long after the unlock the window is still given that night. The window's own ease takes it.
  public static let wakeMinutes = 30.0
  /// The bars of the listening waveform, as drawn.
  public static let waveform: [Double] = [
    8, 14, 22, 32, 26, 40, 52, 46, 56, 60, 44, 34, 40, 50, 38, 26, 30, 18, 12, 8,
  ]

  // What a control does under a finger, in seconds.
  /// How much of a control shows while it's pressed, and how long that takes to go.
  public static let pressed = 0.6
  public static let pressedGoes = 0.15
  /// A control that turns, and then what comes, goes and moves around it.
  public static let turns = 0.2
  public static let rearranges = 0.25
  /// What goes from a page that stays is gone by then, and what comes begins to.
  public static let goes = rearranges * wordsLeave
  /// One picture of the screen, for what waits and is then there at once. iPhone doesn't wait at all for
  /// a movement that takes no time.
  public static let onePicture = 1.0 / 60
  /// How often a page that's left alone is looked at, for a sheet over it.
  public static let looksForCover = 1.0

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
  /// With Reduce Motion the next page is drawn by then, or comes as it is. Many times what that takes.
  public static let drawnAtMost = 1.0
  /// A page takes this long to be on show, and a finger that dragged one to have let go of everything.
  public static let settles = 0.25
  /// How far the step, such as "2 of 8", moves back toward its arrow.
  public static let stepPull = 19.5
  /// The cross is wider than the arrow, so the count stands further off.
  public static let stepPullAfterClose = 12.0
  /// A button that can't do anything just now.
  public static let unavailable = 0.35
  /// The end of the id of the tap that's never held back once it's on a page.
  public static let urgent = "urgent"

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
  /// Let go too soon, the page is back in its place after this long.
  public static let fallsBack = 0.3
  /// Going left faster than this, the finger has changed its mind.
  public static let dragBackTurned = 50.0

  /// Words on a picture are dark from this hour to that one, by the clock of the place.
  public static let darkWordsFromHour = 7
  public static let darkWordsUntilHour = 17

  /// The window a page is about, among its words where large text leaves none behind them.
  public static let windowAmongWords = 240.0
  /// The words in Tonight's sky, as tall and as wide as they usually are.
  public static let wordsOnTonight = (width: 200.0, height: 137.0)
  /// A screen under this has no room to spare. Of the iPhones, only the smallest is.
  public static let shortScreen = 700.0
  /// A widget on a page, as tall as it is on the Home Screen, and on a short screen.
  public static let sample = 158.0
  public static let shortSample = 112.0
  /// The least size a word too wide for its place comes down to.
  public static let leastForALongWord = TextSize.large
  /// Letters from which a word is measured at the largest sizes, and a number at any size.
  public static let longWord = 7
  public static let longNumber = 11
  /// What's past the edge of a page shows through this much of it, over the foot and under the clock.
  public static let fadeOverFoot = 48.0
  public static let fadeUnderClock = 16.0
  /// What covers more than this at the bottom is a keyboard, and not iPhone's own bar.
  public static let leastKeyboard = 100.0
  /// The line of the clock on the smallest iPhone.
  public static let leastTop = 20.0
  /// A held − or +, in seconds: until its first step, from one to the next, how long before those come
  /// faster, and how soon after one the finger's lift still belongs to the hold.
  public static let heldFirst = 0.5
  public static let heldEach = 0.1
  public static let heldBeforeFaster = 1.5
  public static let heldFaster = 0.06
  public static let heldGap = 0.2
}
