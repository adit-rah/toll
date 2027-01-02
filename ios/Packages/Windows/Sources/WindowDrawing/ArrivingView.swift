#if canImport(SwiftUI)
  import Promises
  import SwiftUI
  import WindowEngine

  import struct WindowEngine.Picture

  /// A moment on one page: the evening and the night as that page has them. A view that goes on from the
  /// page before is moved as a whole by whoever holds it.
  struct MomentView: View {
    let arriving: Arriving
    let page: Placement
    let size: CGSize
    let clock: TimeInterval

    var body: some View {
      let page = page.sized(size)
      let evening = arriving.evening(on: page)
      ArrivingView(
        turns: arriving.turns, evening: evening, night: arriving.night(on: page),
        page: arriving.goesTo(on: page), life: Life(clock: clock, tilts: evening.isAlive))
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
    let life: Life

    var body: some View {
      let (evening, night) = (Drawn(evening), Drawn(night))
      TimelineView(.animation) { timeline in
        depths(
          evening, night, timeline.date,
          Arrival.frame(
            of: turns, at: .now,
            inkTurns: Arrival.inkTurns(self.evening, self.night)))
      }
    }

    private func depths(
      _ evening: Drawn, _ night: Drawn, _ date: Date, _ frame: Arrival.Frame
    ) -> some View {
      let moved = evening.depths.moved(frame, allGone: self.evening.allGone, page: page)
      func light(_ elements: [Element]) -> some View {
        shapes(elements).hanging(evening.hangs, share: 1 - frame.down)
          .offset(x: moved.x, y: moved.y).opacity(frame.light)
      }
      // The night stands straight, so the lean it had goes with the evening.
      func leans(_ points: Double) -> Leans {
        Leans(points: points * (1 - frame.night), tilts: life.tilts, widens: true)
      }
      return ZStack {
        shapes(evening.depths.sky).reaching(down: evening.horizon, drawn: evening.horizon)
        shapes(night.depths.sky).reaching(down: night.horizon, drawn: night.horizon)
          .opacity(frame.night)
        shapes(evening.depths.stars).opacity(1 - frame.night)
        Anew(key: night.depths.stars, horizon: night.horizon) { shapes(night.depths.stars) }
          .opacity(frame.stars)
        shapes(night.depths.moon).hanging(night.hangs).opacity(frame.stars)
        light(evening.depths.light)
        // They go on the way they were going, and thin away with the evening.
        CloudsNow(clouds: self.evening.clouds, date: date, life: life).opacity(1 - frame.night)
        CloudsNow(clouds: self.night.clouds, date: date, life: life).opacity(frame.night)
        light(evening.depths.through)
        turning(evening.depths.far, night.depths.far, frame.night).modifier(leans(Tilt.far))
        ForEach(self.evening.passing) { PassingNow(passing: $0, date: date, life: life) }
          .modifier(leans(Tilt.far)).opacity(1 - frame.night)
        if let living = evening.living {
          LivingNow(living: living, mask: self.evening.mask, date: date, life: life)
            .modifier(leans(Tilt.near)).opacity(1 - frame.night)
        }
        Anew(key: self.night.isTall, horizon: night.horizon) {
          turning(evening.near, night.near, frame.night).modifier(leans(Tilt.near))
          turning(evening.ground, night.ground, frame.night)
        }
        GrainOverlay(strength: self.evening.grain)
      }
      .overlay(alignment: .bottom) { under(frame.night) }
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
    /// The small thing that lives in it, while it goes on, and otherwise where it rests among the near.
    let living: Living?
    let near: [Element]
    let ground: [Element]

    let horizon: Double

    var hangs: Double? { depths.hangs.map { $0 - horizon } }

    init(_ picture: Picture) {
      depths = Depths(picture.below)
      horizon = picture.horizon
      living = picture.living?.moves == true ? picture.living : nil
      let rests = living == nil ? picture.living?.elements(at: 0) ?? [] : []
      near = Batches.joined(rests) + picture.near
      ground = picture.footing
    }
  }
#endif
