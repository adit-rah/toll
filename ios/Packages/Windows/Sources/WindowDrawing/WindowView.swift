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
  public struct WindowView: View {
    /// The light going down or coming up, and the evening and the night it goes between.
    public struct Arriving {
      let turns: [Arrival.Turn]
      let evening: WindowFacts
      let night: WindowFacts
      /// Where the light stood as apps were locked.
      let stood: Placement.Light

      public init(
        _ turns: [Arrival.Turn], evening: WindowFacts, night: WindowFacts, stood: Placement.Light
      ) {
        (self.turns, self.evening, self.night, self.stood) = (turns, evening, night, stood)
      }

      var began: ContinuousClock.Instant? { turns.first?.began }
    }

    private let arriving: Arriving?
    private let facts: WindowFacts
    /// Everything but the size, which is the view's own.
    private let placement: Placement
    private let runs: Bool
    private let ahead: TimeInterval
    /// How what hangs in the sky goes to where it is on this page. Nil where it's there at once.
    private let goesOn: Animation?
    @State private var onShow = OnShow()
    /// The start of the moment that has been drawn over the still picture.
    @State private var covered: ContinuousClock.Instant?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `placement` says where the words, the buttons and the land are, in this view's points; its size
    /// is this view's. `ahead` is how far the hour a page asked for lies from the phone's: a running
    /// window starts from there.
    public init(
      _ facts: WindowFacts, _ placement: Placement, runs: Bool = true, ahead: TimeInterval = 0,
      arriving: Arriving? = nil, goesOn: Animation? = nil
    ) {
      (self.facts, self.placement, self.runs) = (facts, placement, runs)
      (self.ahead, self.arriving, self.goesOn) = (ahead, arriving, goesOn)
    }

    /// `horizon`, `words` and `buttons` are in this view's points.
    public init(
      _ facts: WindowFacts, style: Placement.Style = .screen, horizon: Double? = nil,
      words: [CGRect] = [], buttons: [CGRect] = [], runs: Bool = true
    ) {
      self.init(
        facts,
        Placement(
          width: 0, height: 0, style: style, horizon: horizon, words: words.map(Box.init),
          buttons: buttons.map(Box.init)), runs: runs)
    }

    public var body: some View {
      GeometryReader { space in
        ZStack {
          Group {
            if runs {
              TimelineView(Changes(span: facts.span)) { timeline in
                still(at: timeline.date, size: space.size)
              }
            } else {
              still(at: facts.now, size: space.size)
            }
          }
          // It's still the one drawn for the page before, and whoever holds this one has moved it.
          .offset(y: keeps == nil ? 0 : (placement.land ?? 0) - (onShow.land ?? 0))
          // Over the other, and not that one hidden: what nobody can see may not be drawn yet.
          .zIndex(keeps == nil ? 0 : 1)
          if let arriving {
            MomentView(
              arriving: arriving, page: placement, size: space.size, fades: reduceMotion)
          }
        }
        // Faded as one: each by itself, the night showed through the evening over it.
        .compositingGroup()
      }
      .environment(\.goesOn, reduceMotion ? nil : goesOn)
      .accessibilityHidden(true)
      .task(id: arriving?.began) {
        guard let began = arriving?.began else { return }
        try? await Task.sleep(until: began, clock: .continuous)
        if !Task.isCancelled { covered = began }
      }
    }

    /// What was on show stays until the moment over it has been drawn. New drawings are empty at first,
    /// and the view behind a question went blank as its apps were locked.
    private var keeps: PictureView? {
      guard let began = arriving?.began, began != covered else { return nil }
      return onShow.picture
    }

    private func still(at now: Date, size: CGSize) -> PictureView {
      if var keeps {
        keeps.hangs = hangs(as: keeps, size)
        return keeps
      }
      let new = frame(at: now, size: size)
      if arriving == nil { (onShow.picture, onShow.land) = (new, placement.land) }
      return new
    }

    /// Where on this page the light or the moon of the kept picture will be.
    private func hangs(as kept: PictureView, _ size: CGSize) -> Double? {
      guard goesOn != nil, let arriving else { return kept.hangs }
      var place = placement
      place.night = Depths(kept.picture.below).isNight
      place.light = arriving.stood
      return hangs(picture(place.night ? arriving.night : arriving.evening, place, size))
    }

    private func hangs(_ picture: Picture) -> Double? {
      Depths(picture.below).hangs.map { $0 - (placement.land ?? 0) }
    }

    private func frame(at now: Date, size: CGSize) -> PictureView {
      var facts = facts
      facts.now = runs ? Redraw.still(now + ahead, span: facts.span) : now
      facts.moves = facts.moves && !reduceMotion
      // After the lock nothing slides.
      let locked = placement.night || facts.span?.contains(facts.now) == true
      let picture = picture(facts, placement, size)
      return PictureView(
        picture: picture, now: now, runs: runs,
        tilts: runs && facts.moves && !locked && placement.style == .screen,
        drawnAt: placement.style == .screen ? placement.land : nil, hangs: hangs(picture))
    }

    private func picture(_ facts: WindowFacts, _ placement: Placement, _ size: CGSize) -> Picture {
      WindowEngine().draw(facts, placement.sized(size))
    }
  }

  /// The picture a window drew last, before a moment began.
  @MainActor private final class OnShow {
    var picture: PictureView?
    /// Where its land begins.
    var land: Double?
  }

  extension Placement {
    func sized(_ size: CGSize) -> Placement {
      var placement = self
      (placement.width, placement.height) = (size.width, size.height)
      return placement
    }
  }

  /// A friend's window: small in its frame, or behind a whole page.
  public struct FriendWindowView: View {
    private let window: FriendWindow
    private let now: Date
    private let sky: SkyPlace
    private let behind: Placement?
    private let bare: Bool

    /// `behind` is where a page has its words and its land, in this view's points. Without it it's the
    /// small one, and `bare` is the view out of that alone, with no shape or frame.
    public init(
      _ window: FriendWindow, now: Date, sky: SkyPlace, behind: Placement? = nil,
      bare: Bool = false
    ) {
      self.bare = bare
      self.window = window
      self.now = now
      self.sky = sky
      self.behind = behind
    }

    public var body: some View {
      GeometryReader { space in
        PictureView(picture: picture(space.size), now: now, runs: false)
      }
      .accessibilityHidden(true)
    }

    private func picture(_ size: CGSize) -> Picture {
      guard let behind else {
        return WindowEngine().friend(
          window, now: now, sky: sky, width: size.width, height: size.height, bare: bare)
      }
      return WindowEngine().friend(
        window, now: now, sky: sky, behind: behind.sized(size))
    }
  }

  struct PictureView: View {
    let picture: Picture
    let now: Date
    let runs: Bool
    var tilts = false
    /// Where its land begins, behind a page.
    var drawnAt: Double?
    /// How far over its land the light or the moon is to hang on the page.
    var hangs: Double?
    @Environment(\.scenePhase) private var phase
    @State private var onScreen = true
    @State private var sensor = TiltSensor()

    var body: some View {
      ZStack {
        if let drawnAt {
          depths(drawnAt)
        } else {
          Shapes(elements: picture.below, mask: picture.mask).equatable()
        }
        if let climbing {
          LivingView(
            living: climbing, mask: picture.mask, paused: phase != .active || !onScreen)
        }
        Shapes(elements: still + picture.above, mask: picture.mask).equatable()
        GrainOverlay(strength: picture.grain)
      }
      .background(alignment: .top) { if drawnAt != nil { SkyOver(tint: picture.skyTop) } }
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

    /// What hangs in the sky goes by itself to where the next page has it. The far land slides a little
    /// over the sky as the phone is tilted, and the light stays put.
    @ViewBuilder private func depths(_ land: Double) -> some View {
      let depths = Depths(picture.below)
      Shapes(elements: depths.sky, mask: picture.mask).equatable()
      StarsView(stars: depths.stars, mask: picture.mask)
      Shapes(elements: depths.moon + depths.light, mask: picture.mask).equatable()
        .hanging(at: hangs, drawnAt: depths.hangs.map { $0 - land })
      Shapes(elements: depths.far, mask: picture.mask).equatable()
        // A little wider than the picture, so sliding shows no edge.
        .scaleEffect(x: tilts ? 1.02 : 1)
        .offset(x: tilts ? sensor.tilt.far : 0)
    }
  }

  /// The living thing in a canvas of its own, no bigger than the ground it covers, so little is drawn
  /// again each time.
  struct LivingView: View {
    let living: Living
    let mask: Outline?
    let paused: Bool

    var body: some View {
      let area = living.area
      return TimelineView(
        .animation(
          minimumInterval: 1 / WindowEngine.framesPerSecond, paused: paused || !living.moves)
      ) { timeline in
        Shapes(
          elements: Batches.joined(
            living.elements(at: timeline.date.timeIntervalSince1970)),
          mask: mask, origin: CGPoint(x: area.x, y: area.y))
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
