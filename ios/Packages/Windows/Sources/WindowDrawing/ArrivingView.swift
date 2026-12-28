#if canImport(SwiftUI)
  import SwiftUI
  import WindowEngine

  import struct WindowEngine.Picture

  /// One moment, played once from the picture before to the picture now. Each depth is drawn once;
  /// only where it is and how strongly it shows change from frame to frame.
  struct ArrivingView: View {
    let kind: Arrival
    let old: Picture
    let new: Picture
    let now: Date
    let horizon: Double
    @State private var progress = 0.0

    var body: some View {
      Playing(progress: progress, moment: self)
        .onAppear { withAnimation(.linear(duration: kind.seconds)) { progress = 1 } }
    }
  }

  private struct Playing: View, @preconcurrency Animatable {
    var progress: Double
    let moment: ArrivingView

    var animatableData: Double {
      get { progress }
      set { progress = newValue }
    }

    var body: some View {
      let frame = moment.kind.frame(at: progress)
      ZStack {
        switch moment.kind {
        case .set:
          // The old picture leaves from over the new one.
          layers(moment.new, frame, stars: frame.stars)
          layers(moment.old, frame, sinking: true)
            .compositingGroup()
            .opacity(frame.before)
        case .rise:
          layers(moment.old, frame)
          layers(moment.new, frame, sinking: true, dawning: true)
        }
        GrainOverlay(strength: moment.new.grain)
      }
      .compositingGroup()
    }

    private func layers(
      _ picture: Picture, _ frame: Arrival.Frame, stars: Double = 1, sinking: Bool = false,
      dawning: Bool = false
    ) -> some View {
      let depths = Depths(picture.below)
      let near =
        (picture.living?.elements(at: moment.now.timeIntervalSince1970) ?? []) + picture.above
      return ZStack {
        ZStack {
          Shapes(elements: depths.sky, mask: picture.mask).equatable()
          Shapes(elements: depths.stars, mask: picture.mask).equatable().opacity(stars)
        }
        .mask { if dawning { fromHorizon(frame.sky) } else { Color.black } }
        Shapes(elements: depths.light, mask: picture.mask).equatable()
          .offset(y: sinking ? depths.drop(to: moment.horizon) * frame.lightDown : 0)
          .opacity(sinking ? frame.light : 1)
        ZStack {
          Shapes(elements: depths.far, mask: picture.mask).equatable()
          Shapes(elements: near, mask: picture.mask).equatable()
        }
        .opacity(dawning ? frame.land : 1)
      }
    }

    /// Everything, once the sky has come all the way up; before that, what's near the horizon first.
    private func fromHorizon(_ share: Double) -> some View {
      GeometryReader { space in
        let height = max(1, space.size.height)
        let edge = moment.horizon / height * (1 - share)
        LinearGradient(
          stops: [
            .init(color: .black.opacity(share >= 1 ? 1 : 0), location: max(0, edge - 0.15)),
            .init(color: .black, location: edge),
          ], startPoint: .top, endPoint: .bottom)
      }
    }
  }
#endif
