#if canImport(SwiftUI)
  import Promises
  import SwiftUI
  import WindowDevice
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
  public struct WindowView: View, @preconcurrency Animatable {
    /// A moment being played, what the window showed before it, and how far down its light was.
    public struct Arriving {
      let kind: Arrival
      let from: WindowFacts
      let pull: Double

      public init(kind: Arrival, from: WindowFacts, pull: Double) {
        (self.kind, self.from, self.pull) = (kind, from, pull)
      }
    }

    private let arriving: Arriving?
    private let facts: WindowFacts
    private let style: Placement.Style
    private let horizon: Double?
    private let clearTop: Double
    private let words: [CGRect]
    private let buttons: [CGRect]
    private let runs: Bool
    private let ahead: TimeInterval
    private var pull: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `horizon`, `words` and `buttons` are in this view's points. `pull` draws the light down under a
    /// finger: 0 where it hangs, 1 out of sight, `WindowEngine.pullDistance` points lower. `ahead` is how
    /// far the hour a page asked for lies from the phone's: a running window starts from there.
    public init(
      _ facts: WindowFacts, style: Placement.Style = .screen, horizon: Double? = nil,
      words: [CGRect] = [], buttons: [CGRect] = [], runs: Bool = true,
      ahead: TimeInterval = 0, pull: Double = 0,
      arriving: Arriving? = nil, clearTop: Double = 0
    ) {
      self.clearTop = clearTop
      self.arriving = arriving
      self.facts = facts
      self.style = style
      self.horizon = horizon
      self.words = words
      self.buttons = buttons
      self.runs = runs
      self.ahead = ahead
      self.pull = pull
    }

    /// Let go too soon, the light glides back up.
    public var animatableData: Double {
      get { pull }
      set { pull = newValue }
    }

    public var body: some View {
      GeometryReader { space in
        if let arriving, !reduceMotion {
          ArrivingView(
            kind: arriving.kind, old: picture(arriving.from, space.size, pull: arriving.pull),
            new: picture(facts, space.size, pull: pull), now: facts.now,
            horizon: horizon ?? space.size.height * 0.66)
        } else if runs {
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
      facts.now = runs ? Redraw.still(now + ahead, span: facts.span) : now
      facts.moves = facts.moves && !reduceMotion
      // After the lock nothing slides.
      let locked = facts.span?.contains(facts.now) == true
      return PictureView(
        picture: picture(facts, size, pull: pull), now: now, runs: runs,
        tilts: runs && facts.moves && !locked && style == .screen)
    }

    private func picture(_ facts: WindowFacts, _ size: CGSize, pull: Double) -> Picture {
      var placement = Placement(
        width: size.width, height: size.height, style: style, horizon: horizon,
        words: words.map(Box.init), buttons: buttons.map(Box.init), pull: pull)
      placement.clearTop = clearTop
      return WindowEngine().draw(facts, placement)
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
    var tilts = false
    @Environment(\.scenePhase) private var phase
    @State private var onScreen = true
    @State private var sensor = TiltSensor()

    var body: some View {
      ZStack {
        if tilts {
          depths
        } else {
          Shapes(elements: picture.below, mask: picture.mask).equatable()
        }
        if let climbing { moving(climbing) }
        Shapes(elements: still + picture.above, mask: picture.mask).equatable()
        GrainOverlay(strength: picture.grain)
      }
      .compositingGroup()
      .onAppear {
        onScreen = true
        sensor.read(tilts && phase == .active)
      }
      .onDisappear {
        onScreen = false
        sensor.read(false)
      }
      .onChange(of: tilts && onScreen && phase == .active) { _, wanted in sensor.read(wanted) }
    }

    private var climbing: Living? { runs && picture.living?.moves == true ? picture.living : nil }

    /// The living thing where it stands still, in one drawing with what's over it. In a small canvas of
    /// its own iPhone lent its place to the next page's words: they stood beside the chimney for a moment.
    private var still: [Element] {
      guard climbing == nil, let living = picture.living else { return [] }
      return Batches.joined(living.elements(at: now.timeIntervalSince1970))
    }

    /// What's behind the near land, each depth sliding its own way.
    @ViewBuilder private var depths: some View {
      let depths = Depths(picture.below)
      Shapes(elements: depths.sky + depths.stars, mask: picture.mask).equatable()
      Shapes(elements: depths.light, mask: picture.mask).equatable()
        .offset(x: sensor.tilt.light)
      Shapes(elements: depths.far, mask: picture.mask).equatable()
        // A little wider than the picture, so sliding shows no edge.
        .scaleEffect(1.02, anchor: .bottom)
        .offset(x: sensor.tilt.far)
    }

    /// Its own canvas, no bigger than the ground it covers, so little is drawn again each time.
    private func moving(_ living: Living) -> some View {
      let area = living.area
      return TimelineView(
        .animation(
          minimumInterval: 1 / WindowEngine.framesPerSecond, paused: phase != .active || !onScreen)
      ) { timeline in
        Shapes(
          elements: Batches.joined(living.elements(at: timeline.date.timeIntervalSince1970)),
          mask: picture.mask, origin: CGPoint(x: area.x, y: area.y))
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
