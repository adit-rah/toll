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
    var x = 0.0
    let by: Double

    func effectValue(size: CGSize) -> ProjectionTransform {
      ProjectionTransform(CGAffineTransform(translationX: x, y: by))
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

  /// A part another page has drawn otherwise: the stars, since its words leave them another sky, or a
  /// house, where only one of the two has room for it, with the ground in front of it. The old one fades off and the new one comes, each
  /// over its own skyline: carried by the new one's, the old stars jumped first.
  struct Anew<Key: Hashable, Content: View>: View {
    let key: Key
    /// Where the land meets the sky in what's drawn here.
    let horizon: Double
    @ViewBuilder let content: Content

    var body: some View {
      ZStack {
        ZStack { content }.compositingGroup().modifier(Shifted(by: -horizon)).id(key)
          .transition(.opacity.animation(.easeOut(duration: anewSeconds)))
      }
      .modifier(Shifted(by: horizon))
    }
  }

  /// A land another page has in other colors, or with another sky over it. The new one comes over the old,
  /// both on one skyline, and the old one is taken away under it: one land, whose colors change.
  struct Recolored<Content: View>: View {
    let hour: PictureView.Hour
    /// Where the land meets the sky in what's drawn here.
    let horizon: Double
    @ViewBuilder let content: Content

    var body: some View {
      ZStack {
        ZStack { content }.compositingGroup().modifier(Shifted(by: -horizon)).id(hour)
          .transition(
            .asymmetric(
              insertion: .opacity.animation(.easeInOut(duration: recolorSeconds)),
              removal: .opacity.animation(
                .linear(duration: goneSeconds).delay(recolorSeconds))))
      }
      .modifier(Shifted(by: horizon))
    }
  }

  /// As long as the view takes to where the next page has it, and then one picture of the screen.
  private let recolorSeconds = 0.25
  private let goneSeconds = 1.0 / 60

  /// As long as the old words take to go, more or less: a house stands where the new ones come.
  private let anewSeconds = 0.15

  /// The sky over the picture's own top edge, for while it stands lower than it was drawn for.
  struct SkyOver: View {
    let tint: Tint?

    var body: some View {
      (tint?.color() ?? .clear).frame(height: Self.height).offset(y: -Self.height)
    }

    private static let height = 200.0
  }
#endif
