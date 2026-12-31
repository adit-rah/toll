#if canImport(SwiftUI)
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  /// What the app does for the stage. The stage moves between pages itself; everything that reaches
  /// past the screen is asked for here.
  @MainActor public protocol StageHost: AnyObject {
    /// The moment, read again whenever the page may have changed.
    func snapshot() -> Snapshot
    /// Turns over when something changed that no tap on this page caused, so it's read again.
    var revision: Int { get }
    /// Sends a command, asks iPhone, calls, texts, opens or shares. What it returns goes back to the
    /// page, such as iPhone's answer.
    func carryOut(_ step: PageStep) async -> PageInput?
    /// The commands of one tap, in their order. What comes back goes to the page.
    func carryOut(together steps: [PageStep]) async -> [PageInput]
    /// After the lock: the screen as low as it goes. iPhone puts it back once the phone is locked.
    func dimScreen()
    /// Told of each page and tap as it happens, for whoever keeps a note of them. Nothing comes back.
    func saw(_ moment: StageMoment)
  }

  extension StageHost {
    public func saw(_ moment: StageMoment) {}

    public func carryOut(together steps: [PageStep]) async -> [PageInput] {
      var answers: [PageInput] = []
      for step in steps { if let answer = await carryOut(step) { answers.append(answer) } }
      return answers
    }
  }

  /// What the picture behind a page, or in a part of it, is asked to draw.
  public struct StageBackdrop: Sendable {
    /// Nil is the person's own window, as it looks now.
    public let picture: Page.Picture?
    public let snapshot: Snapshot
    /// Where the first word on the land begins, from the top of the screen. The skyline, the near house
    /// and the fade into the ground are all worked out from it. Nil where no land shows.
    public let landBegins: Double?
    /// The view keeps its place whatever the words say: Tonight.
    public let holdsStill: Bool
    public let skyLight: Page.SkyLight
    /// How far the evening has gone here, from 0 to 1. Nil is the hour it is.
    public let evening: Double?
    /// It draws its night, at whatever hour it's opened: apps are locked, or someone can't sleep.
    public let afterLock: Bool

    // From here to `moves`, and `horizon` and `buttons`: until the windows go by `landBegins`.
    /// Points the light has been dragged down.
    public let pulled: Double
    /// Whether the small thing in the window may move here.
    public let moves: Bool
    /// A moment the window is playing.
    public let arriving: PictureMoment?

    /// A part's own small picture, not the page's.
    public let thumbnail: Bool
    /// What a widget says, for a widget on the window instead of the window alone.
    public let widget: Message?
    /// The night to draw it for.
    public let span: Span?
    /// Where the words on the picture are, and where the land should begin, in its own points.
    public let words: [CGRect]
    public let horizon: Double?
    /// Where the buttons on the picture are, in its own points.
    public let buttons: [CGRect]
    /// The light stays below this, out from under the status bar and the way back, and nothing small
    /// is drawn above it.
    public let clearTop: Double

    public init(
      picture: Page.Picture?, snapshot: Snapshot, pulled: Double = 0, moves: Bool = false,
      thumbnail: Bool = false, words: [CGRect] = [], horizon: Double? = nil,
      buttons: [CGRect] = [], home: Bool? = nil, arriving: PictureMoment? = nil,
      clearTop: Double = 0, widget: Message? = nil, landBegins: Double? = nil,
      holdsStill: Bool = false, skyLight: Page.SkyLight = .absent, evening: Double? = nil,
      afterLock: Bool = false
    ) {
      self.landBegins = landBegins
      self.holdsStill = holdsStill
      self.skyLight = skyLight
      self.evening = evening
      self.afterLock = afterLock
      self.widget = widget
      self.clearTop = clearTop
      self.arriving = arriving
      self.buttons = buttons
      self.thumbnail = thumbnail
      // Tonight's own page is the one that says so.
      span = SkySpan.of(snapshot, home: home ?? moves)
      self.words = words
      self.horizon = horizon
      self.picture = picture
      self.snapshot = snapshot
      self.pulled = pulled
      self.moves = moves
    }
  }
#endif
