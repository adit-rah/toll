#if canImport(SwiftUI)
  import Promises
  import SwiftUI
  import WindowEngine

  import struct WindowEngine.Picture

  /// A moment on one page. A view that goes on from the page before is drawn once, where it stood, and
  /// goes with the words to where they are now, higher or lower.
  struct MomentView: View {
    let arriving: WindowView.Arriving
    let page: Placement
    let size: CGSize
    let fades: Bool
    private let goesOn: Bool
    @State private var before: Placement

    init(
      _ arriving: WindowView.Arriving, _ page: Placement, _ size: CGSize, goesOn: Bool, fades: Bool
    ) {
      (self.arriving, self.page, self.size, self.fades) = (arriving, page, size, fades)
      // Tonight's view stands still whatever its words say.
      self.goesOn = goesOn && !page.home
      _before = State(initialValue: page)
    }

    private var drawn: Placement { goesOn ? before : page }

    var body: some View {
      let higher = (page.land ?? 0) - (drawn.land ?? 0)
      ArrivingView(
        turns: arriving.turns, evening: evening(arriving.stood), night: night, page: goesTo,
        fades: fades
      )
      .offset(y: higher)
      .animation(fades ? nil : .easeInOut(duration: Arrival.landMoves), value: higher)
    }

    private func evening(_ light: Placement.Light) -> Picture {
      var place = drawn.sized(size)
      (place.night, place.light) = (false, light)
      return WindowEngine().draw(arriving.evening, place)
    }

    private var night: Picture {
      var place = drawn.sized(size)
      place.night = true
      return WindowEngine().draw(arriving.night, place)
    }

    private var goesTo: Box? {
      guard arriving.turns.last?.kind == .rise, page.light != arriving.stood else { return nil }
      return Depths(evening(page.light).below).sheet
    }
  }

  /// The light going down or coming up, over the page's own picture. Each depth is drawn once; only where
  /// the light is and how strongly each shows change from frame to frame, by the clock and never by when
  /// a page came.
  struct ArrivingView: View {
    let turns: [Arrival.Turn]
    /// The evening and the night it goes between, both as the view stood when this began.
    let evening: Picture
    let night: Picture
    /// Where the page has the light, if that isn't where the evening has it.
    let page: Box?
    let fades: Bool

    var body: some View {
      let (evening, night) = (Drawn(evening), Drawn(night))
      TimelineView(.animation) { _ in
        depths(
          evening, night,
          Arrival.frame(
            of: turns, at: .now, fades: fades,
            inkTurns: (self.evening.ink == .dark) != (self.night.ink == .dark)))
      }
    }

    private func depths(_ evening: Drawn, _ night: Drawn, _ frame: Arrival.Frame) -> some View {
      let moved = evening.depths.moved(frame, allGone: self.evening.allGone, page: page)
      return ZStack {
        shapes(evening.depths.sky)
        shapes(night.depths.sky).opacity(frame.night)
        shapes(evening.depths.stars).opacity(1 - frame.night)
        shapes(night.depths.stars).opacity(frame.stars)
        shapes(evening.glow).offset(x: moved.x, y: moved.y).opacity(frame.glow)
        shapes(evening.sheet).offset(x: moved.x, y: moved.y).opacity(frame.sheet)
        turning(evening.depths.far, night.depths.far, frame.night)
        turning(evening.near, night.near, frame.night)
        turning(evening.ground, night.ground, frame.ground)
        GrainOverlay(strength: self.evening.grain)
      }
      .overlay(alignment: .bottom) { under(frame.ground) }
      .compositingGroup()
      .opacity(frame.shows)
    }

    /// What's under the picture's own edge once it stands higher.
    private func under(_ share: Double) -> some View {
      ZStack {
        evening.ground.color()
        night.ground.color().opacity(share)
      }
      .frame(height: Self.under)
      .offset(y: Self.under)
    }

    private static let under = 200.0

    /// One becomes the other. Added together and not laid over each other, so each end is exactly its own
    /// picture, edges and haze too.
    private func turning(_ evening: [Element], _ night: [Element], _ share: Double) -> some View {
      ZStack {
        shapes(evening).opacity(1 - share)
        shapes(night).opacity(share).blendMode(.plusLighter)
      }
      .compositingGroup()
    }

    private func shapes(_ elements: [Element]) -> some View {
      Shapes(elements: elements, mask: evening.mask).equatable()
    }
  }

  /// A picture in the parts that move or fade by themselves.
  private struct Drawn {
    let depths: Depths
    let glow: [Element]
    let sheet: [Element]
    /// With the small thing that lives in it, where it rests.
    let near: [Element]
    let ground: [Element]

    init(_ picture: Picture) {
      depths = Depths(picture.below)
      glow = depths.light.filter { $0.role != .light }
      sheet = depths.light.filter { $0.role == .light }
      near =
        Batches.joined(picture.living?.elements(at: 0) ?? [])
        + picture.above.filter { $0.role != .ground }
      ground = picture.above.filter { $0.role == .ground }
    }
  }
#endif
