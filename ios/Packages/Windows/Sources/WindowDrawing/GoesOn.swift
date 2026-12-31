#if canImport(SwiftUI)
  import SwiftUI
  import WindowEngine

  extension EnvironmentValues {
    /// How what hangs in the sky goes from where the page before had it. Nil where it's there at once.
    @Entry var goesOn: Animation?
  }

  extension View {
    /// The light or the moon hangs `height` over the land, which is below zero, and goes there from where
    /// the page before had it: the words leave it less sky on one page than on another.
    /// `share` is how much of the way counts: none of it once it's behind the land.
    func hanging(_ height: Double?, share: Double = 1) -> some View {
      modifier(Hanging(height: height ?? 0, drawn: height ?? 0, share: share))
    }

    func hanging(at height: Double?, drawnAt drawn: Double?) -> some View {
      modifier(Hanging(height: height ?? drawn ?? 0, drawn: drawn ?? 0, share: 1))
    }

    /// The sky goes from the top of the screen to where the land is, wherever that is on its way. Moved
    /// with the land, all of it changed color at once.
    func reaching(down land: Double, drawn: Double) -> some View {
      modifier(Reaching(land: land, drawn: drawn))
    }
  }

  private struct Hanging: ViewModifier {
    let height: Double
    let drawn: Double
    let share: Double
    @Environment(\.goesOn) private var goesOn

    func body(content: Content) -> some View {
      content.modifier(Hung(height: height, drawn: drawn, share: share))
        .animation(goesOn, value: height)
    }
  }

  private struct Reaching: ViewModifier {
    let land: Double
    let drawn: Double
    @Environment(\.goesOn) private var goesOn

    func body(content: Content) -> some View {
      content.modifier(Stretched(land: land, drawn: drawn)).animation(goesOn, value: land)
    }
  }

  /// Whoever holds the picture moves all of it to where the land is, so that's taken off again.
  private struct Stretched: GeometryEffect {
    var land: Double
    let drawn: Double
    var animatableData: Double {
      get { land }
      set { land = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
      guard drawn > 0 else { return ProjectionTransform() }
      return ProjectionTransform(
        CGAffineTransform(a: 1, b: 0, c: 0, d: land / drawn, tx: 0, ty: drawn - land))
    }
  }

  /// At once, whatever else moves: an `offset` goes along with the animation of the page that comes.
  struct Shifted: GeometryEffect {
    let by: Double

    func effectValue(size: CGSize) -> ProjectionTransform {
      ProjectionTransform(CGAffineTransform(translationX: 0, y: by))
    }
  }

  /// Only the height is animated. What's drawn is the new page's at once, so it begins right where the
  /// old one was.
  private struct Hung: GeometryEffect {
    var height: Double
    let drawn: Double
    let share: Double
    var animatableData: Double {
      get { height }
      set { height = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
      ProjectionTransform(CGAffineTransform(translationX: 0, y: (height - drawn) * share))
    }
  }

  /// The stars. Another page leaves them another sky, so the old ones fade as the new ones come: they were
  /// all in other places in one frame.
  struct StarsView: View {
    let stars: [Element]
    let mask: Outline?
    @Environment(\.goesOn) private var goesOn
    private static let fades = 0.25

    var body: some View {
      ZStack {
        Shapes(elements: stars, mask: mask).equatable()
          // Always by what they are: told apart only while something moved, they were made anew as that
          // began, and were gone in one frame.
          .id(stars)
          .transition(.opacity.animation(goesOn ?? .easeOut(duration: Self.fades)))
      }
    }
  }

  /// The sky over the picture's own top edge, for while it stands lower than it was drawn for.
  struct SkyOver: View {
    let tint: Tint?

    var body: some View {
      (tint?.color() ?? .clear).frame(height: Self.height).offset(y: -Self.height)
    }

    private static let height = 200.0
  }
#endif
