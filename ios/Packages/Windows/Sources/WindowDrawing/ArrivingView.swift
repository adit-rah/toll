#if canImport(SwiftUI)
  import Promises
  import SwiftUI
  import WindowEngine

  import struct WindowEngine.Picture

  /// A moment on one page: the evening and the night as that page has them. A view that goes on from the
  /// page before is moved as a whole by whoever holds it.
  struct MomentView: View {
    let arriving: WindowView.Arriving
    let page: Placement
    let size: CGSize
    let fades: Bool

    var body: some View {
      ArrivingView(
        turns: arriving.turns, evening: evening(arriving.stood), night: night, page: goesTo,
        fades: fades)
    }

    private func evening(_ light: Placement.Light) -> Picture {
      var place = page.sized(size)
      (place.night, place.light) = (false, light)
      return WindowEngine().draw(arriving.evening, place)
    }

    private var night: Picture {
      var place = page.sized(size)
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
        shapes(evening.depths.sky).reaching(down: evening.horizon, drawn: evening.horizon)
        shapes(night.depths.sky).reaching(down: night.horizon, drawn: night.horizon)
          .opacity(frame.night)
        shapes(evening.depths.stars).opacity(1 - frame.night)
        Anew(key: night.depths.stars, horizon: night.horizon) { shapes(night.depths.stars) }
          .opacity(frame.stars)
        shapes(night.depths.moon).hanging(night.hangs).opacity(frame.stars)
        shapes(evening.depths.light).hanging(evening.hangs, share: 1 - frame.down)
          .offset(x: moved.x, y: moved.y).opacity(frame.light)
        turning(evening.depths.far, night.depths.far, frame.night)
        Anew(key: self.night.isTall, horizon: night.horizon) {
          turning(evening.near, night.near, frame.night)
          turning(evening.ground, night.ground, frame.ground)
        }
        GrainOverlay(strength: self.evening.grain)
      }
      .overlay(alignment: .bottom) { under(frame.ground) }
      .background(alignment: .top) {
        SkyOver(tint: self.evening.skyTop)
        SkyOver(tint: self.night.skyTop).opacity(frame.night)
      }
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
    /// With the small thing that lives in it, where it rests.
    let near: [Element]
    let ground: [Element]

    let horizon: Double

    var hangs: Double? { depths.hangs.map { $0 - horizon } }

    init(_ picture: Picture) {
      depths = Depths(picture.below)
      horizon = picture.horizon
      near =
        Batches.joined(picture.living?.elements(at: 0) ?? [])
        + picture.near
      ground = picture.footing
    }
  }
#endif
