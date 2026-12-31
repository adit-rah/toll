#if canImport(SwiftUI)
  import SwiftUI
  import WindowEngine

  import struct WindowEngine.Picture

  /// One moment, played once from the picture before to the picture now. Each depth is drawn once;
  /// only where the light is and how strongly each shows change from frame to frame.
  struct ArrivingView: View {
    let kind: Arrival
    let old: Picture
    let new: Picture
    let fades: Bool
    @State private var progress = 0.0

    var body: some View {
      Playing(progress: progress, moment: self)
        .onAppear {
          withAnimation(.linear(duration: kind.seconds(fades: fades))) { progress = 1 }
        }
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
      let (old, new) = (moment.old, moment.new)
      let (before, after) = (Depths(old.below), Depths(new.below))
      let frame = moment.kind.frame(
        at: progress, fades: moment.fades, wordsTurn: (old.ink == .dark) != (new.ink == .dark))
      let leaving = 1 - frame.after
      ZStack {
        // The old picture fades off the new one, which is whole under it the whole time.
        Shapes(elements: after.sky, mask: new.mask).equatable()
        Shapes(elements: before.sky, mask: new.mask).equatable().opacity(leaving)
        Shapes(elements: before.stars, mask: new.mask).equatable().opacity(leaving)
        Shapes(elements: after.stars, mask: new.mask).equatable().opacity(frame.stars)
        switch moment.kind {
        case .set: light(before, old, down: frame.lightDown, shown: moment.fades ? leaving : 1)
        case .rise: light(after, new, down: frame.lightDown, shown: moment.fades ? frame.after : 1)
        }
        Shapes(elements: after.far, mask: new.mask).equatable()
        Shapes(elements: before.far, mask: new.mask).equatable().opacity(leaving)
        near(new)
        near(old).compositingGroup().opacity(leaving)
        // The words are on the land in their new color from the start.
        Shapes(elements: new.above.filter { $0.role == .ground }, mask: new.mask).equatable()
        GrainOverlay(strength: new.grain)
      }
      .compositingGroup()
    }

    private func light(_ depths: Depths, _ picture: Picture, down: Double, shown: Double)
      -> some View
    {
      Shapes(elements: depths.light, mask: picture.mask).equatable()
        .offset(y: depths.drop(to: picture.allGone) * down)
        .opacity(shown)
    }

    private func near(_ picture: Picture) -> some View {
      ZStack {
        if let living = picture.living {
          LivingView(living: living, mask: picture.mask, paused: moment.fades)
        }
        Shapes(elements: picture.above.filter { $0.role != .ground }, mask: picture.mask)
          .equatable()
      }
    }
  }
#endif
