#if canImport(SwiftUI)
  import Promises
  import SwiftUI
  import WindowEngine

  /// A Mac has a `Picture` of its own, so ours is named.
  import struct WindowEngine.Picture

  /// A window at full screen, or in a widget. It draws what the engine says and decides nothing.
  ///
  /// In the app it keeps time by itself: the picture is redrawn as the light moves, the one living
  /// thing at a low frame rate, and nothing at all when nothing moves or the app isn't in front. A
  /// widget passes `runs: false` and gets the picture at `facts.now`.
  ///
  /// VoiceOver doesn't see it; the page says what the window shows.
  public struct WindowView: View {
    private let facts: WindowFacts
    private let style: Placement.Style
    private let horizon: Double?
    private let words: [CGRect]
    private let buttons: [CGRect]
    private let runs: Bool
    private let pull: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `horizon`, `words` and `buttons` are in this view's points. `pull` draws the light down under a
    /// finger: 0 where it hangs, 1 out of sight, `WindowEngine.pullDistance` points lower.
    public init(
      _ facts: WindowFacts, style: Placement.Style = .screen, horizon: Double? = nil,
      words: [CGRect] = [], buttons: [CGRect] = [], runs: Bool = true, pull: Double = 0
    ) {
      self.facts = facts
      self.style = style
      self.horizon = horizon
      self.words = words
      self.buttons = buttons
      self.runs = runs
      self.pull = pull
    }

    public var body: some View {
      GeometryReader { space in
        if runs {
          TimelineView(Changes(span: facts.span)) { timeline in
            frame(at: timeline.date, size: space.size)
          }
        } else {
          frame(at: facts.now, size: space.size)
        }
      }
      .accessibilityHidden(true)
    }

    private func frame(at now: Date, size: CGSize) -> some View {
      var facts = facts
      facts.now = runs ? Redraw.still(now, span: facts.span) : now
      facts.moves = facts.moves && !reduceMotion
      let placement = Placement(
        width: size.width, height: size.height, style: style, horizon: horizon,
        words: words.map(Box.init), buttons: buttons.map(Box.init), pull: pull)
      return PictureView(
        picture: WindowEngine().draw(facts, placement), now: now, runs: runs)
    }
  }

  /// A friend's window: small in its frame, or behind a whole page.
  public struct FriendWindowView: View {
    private let window: FriendWindow
    private let now: Date
    private let sky: SkyPlace
    private let words: [CGRect]?
    private let bare: Bool

    /// `words` are the page's, in this view's points. Without them it's the small one, and `bare` is
    /// the view out of that alone, with no shape or frame.
    public init(
      _ window: FriendWindow, now: Date, sky: SkyPlace, behind words: [CGRect]? = nil,
      bare: Bool = false
    ) {
      self.bare = bare
      self.window = window
      self.now = now
      self.sky = sky
      self.words = words
    }

    public var body: some View {
      GeometryReader { space in
        PictureView(picture: picture(space.size), now: now, runs: false)
      }
      .accessibilityHidden(true)
    }

    private func picture(_ size: CGSize) -> Picture {
      guard let words else {
        return WindowEngine().friend(
          window, now: now, sky: sky, width: size.width, height: size.height, bare: bare)
      }
      return WindowEngine().friend(
        window, now: now, sky: sky,
        behind: Placement(width: size.width, height: size.height, words: words.map(Box.init)))
    }
  }

  struct PictureView: View {
    let picture: Picture
    let now: Date
    let runs: Bool
    @Environment(\.scenePhase) private var phase
    @State private var onScreen = true

    var body: some View {
      ZStack {
        Shapes(elements: picture.below, mask: picture.mask).equatable()
        if let living = picture.living { moving(living) }
        Shapes(elements: picture.above, mask: picture.mask).equatable()
        GrainOverlay(strength: picture.grain)
      }
      .compositingGroup()
      .onAppear { onScreen = true }
      .onDisappear { onScreen = false }
    }

    /// Its own canvas, no bigger than the ground it covers, so little is drawn again each time.
    private func moving(_ living: Living) -> some View {
      let area = living.area
      func canvas(_ date: Date) -> some View {
        Shapes(
          elements: Batches.joined(living.elements(at: date.timeIntervalSince1970)),
          mask: picture.mask,
          origin: CGPoint(x: area.x, y: area.y))
      }
      return Group {
        if runs, living.moves {
          TimelineView(
            .animation(
              minimumInterval: 1 / WindowEngine.framesPerSecond,
              paused: phase != .active || !onScreen)
          ) { timeline in
            canvas(timeline.date)
          }
        } else {
          canvas(now)
        }
      }
      .frame(width: area.width, height: area.height)
      .position(x: area.midX, y: area.midY)
    }
  }

  /// The moments the still parts change, the lock time exactly among them.
  private struct Changes: TimelineSchedule {
    let span: Span?

    func entries(from start: Date, mode: TimelineScheduleMode) -> AnyIterator<Date> {
      var next: Date? = start
      return AnyIterator {
        let now = next
        next = now.map { Redraw.next(after: $0, span: span) }
        return now
      }
    }
  }
#endif
