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
    private let arriving: Arriving?
    private let facts: WindowFacts
    /// Everything but the size, which is the view's own.
    private let placement: Placement
    private let runs: Bool
    private let ahead: TimeInterval
    private let clock: TimeInterval
    /// How what hangs in the sky goes to where it is on this page. Nil where it's there at once.
    private let goesOn: Animation?
    @State private var onShow = OnShow()
    /// The start of the moment that has been drawn over the still picture.
    @State private var covered: ContinuousClock.Instant?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `placement` says where the words, the buttons and the land are, in this view's points; its size
    /// is this view's. `ahead` is how far the hour a page asked for lies from the time it is, and a running
    /// window starts from there. `clock` is how far that time is from the phone's, for a film.
    public init(
      _ facts: WindowFacts, _ placement: Placement, runs: Bool = true, ahead: TimeInterval = 0,
      clock: TimeInterval = 0,
      arriving: Arriving? = nil, goesOn: Animation? = nil
    ) {
      (self.facts, self.placement, self.runs) = (facts, placement, runs)
      (self.ahead, self.clock, self.arriving, self.goesOn) = (ahead, clock, arriving, goesOn)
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
          .modifier(Shifted(by: shift(space.size)))
          // Over the other, and not that one hidden: what nobody can see may not be drawn yet.
          .zIndex(keeps == nil ? 0 : 1)
          if let arriving {
            MomentView(arriving: arriving, page: placement, size: space.size)
          }
        }
        // Faded as one: each by itself, the night showed through the evening over it.
        .compositingGroup()
      }
      .environment(\.goesOn, goesOn)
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
      guard let arriving, arriving.began == nil || arriving.began != covered else { return nil }
      return onShow.picture
    }

    private func still(at now: Date, size: CGSize) -> PictureView {
      if var keeps {
        keeps.hangs = hangs(as: keeps, size)
        keeps.stands = stands(size)
        return keeps
      }
      let new = frame(at: now, size: size)
      if arriving == nil { onShow.picture = new }
      return new
    }

    /// Where on this page the light or the moon of the kept picture will be.
    private func hangs(as kept: PictureView, _ size: CGSize) -> Double? {
      guard goesOn != nil, let arriving else { return kept.hangs }
      let page = placement.sized(size)
      let isNight = Depths(kept.picture.below).isNight
      return hangs(isNight ? arriving.night(on: page) : arriving.evening(on: page))
    }

    private func hangs(_ picture: Picture) -> Double? {
      Depths(picture.below).hangs.map { $0 - picture.horizon }
    }

    /// Where the land meets the sky on this page.
    private func stands(_ size: CGSize) -> Double {
      WindowEngine().horizon(facts.window, placement.sized(size))
    }

    private func shift(_ size: CGSize) -> Double {
      keeps.map { stands(size) - $0.picture.horizon } ?? 0
    }

    private func frame(at now: Date, size: CGSize) -> PictureView {
      var facts = facts
      facts.now = runs ? Redraw.still(now + clock + ahead, span: facts.span) : now
      facts.moves = facts.moves && !reduceMotion
      // After the lock nothing slides.
      let locked = placement.night || facts.span?.contains(facts.now) == true
      let picture = picture(facts, placement, size)
      return PictureView(
        picture: picture, now: now, clock: clock, runs: runs,
        tilts: runs && facts.moves && !locked && placement.style == .screen,
        stands: placement.style == .screen && placement.land != nil ? picture.horizon : nil,
        hangs: hangs(picture), hour: hour(placement))
    }

    private func hour(_ page: Placement) -> PictureView.Hour {
      PictureView.Hour(
        evening: page.night ? nil : page.evening, hasLight: !page.night && page.light != .none,
        isNight: page.night)
    }

    private func picture(_ facts: WindowFacts, _ placement: Placement, _ size: CGSize) -> Picture {
      WindowEngine().draw(facts, placement.sized(size))
    }
  }

  /// The picture a window drew last, before a moment began.
  @MainActor private final class OnShow {
    var picture: PictureView?
  }

  extension Placement {
    func sized(_ size: CGSize) -> Placement {
      var placement = self
      (placement.width, placement.height) = (size.width, size.height)
      return placement
    }
  }

  struct PictureView: View {
    let picture: Picture
    let now: Date
    var clock: TimeInterval = 0
    let runs: Bool
    var tilts = false
    /// Behind a page: where its land is to meet its sky.
    var stands: Double?
    /// How far over its land the light or the moon is to hang on the page.
    var hangs: Double?
    var hour = Hour()

    /// What a page says of its view that changes its colors and its sky, and not its land.
    struct Hour: Hashable {
      var evening: Double?
      var hasLight = false
      var isNight = false
    }
    @Environment(\.scenePhase) private var phase
    @State private var onScreen = true
    @State private var sensor = TiltSensor()

    var body: some View {
      ZStack {
        if stands != nil {
          // Under a picture on its way up there's ground too, and not only the grain.
          picture.ground.color()
          Recolored(hour: hour, horizon: picture.horizon) { whole }
        } else {
          whole
        }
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

    private var whole: some View {
      ZStack {
        if let stands {
          depths(stands)
        } else {
          Shapes(elements: picture.below, mask: picture.mask).equatable()
        }
        if let climbing {
          LivingView(
            living: climbing, clock: clock, mask: picture.mask, paused: phase != .active || !onScreen)
        }
        if stands == nil {
          Shapes(elements: still + picture.above, mask: picture.mask).equatable()
        } else {
          Anew(key: picture.isTall, horizon: picture.horizon) {
            Shapes(elements: still + picture.above, mask: picture.mask).equatable()
          }
        }
      }
      .background(alignment: .top) { if stands != nil { SkyOver(tint: picture.skyTop) } }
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
    @ViewBuilder private func depths(_ stands: Double) -> some View {
      let depths = Depths(picture.below)
      Shapes(elements: depths.sky, mask: picture.mask).equatable()
        .reaching(down: stands, drawn: picture.horizon)
      Anew(key: depths.stars, horizon: picture.horizon) {
        Shapes(elements: depths.stars, mask: picture.mask).equatable()
      }
      Shapes(elements: depths.moon + depths.light, mask: picture.mask).equatable()
        .hanging(at: hangs, drawnAt: depths.hangs.map { $0 - picture.horizon })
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
    let clock: TimeInterval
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
            living.elements(at: timeline.date.timeIntervalSince1970 + clock)),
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
