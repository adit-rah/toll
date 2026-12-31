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
    func hanging(_ height: Double?) -> some View { hanging(at: height, drawnAt: height) }

    func hanging(at height: Double?, drawnAt drawn: Double?) -> some View {
      modifier(Hanging(height: height ?? drawn ?? 0, drawn: drawn ?? 0))
    }
  }

  private struct Hanging: ViewModifier {
    let height: Double
    let drawn: Double
    @Environment(\.goesOn) private var goesOn

    func body(content: Content) -> some View {
      content.modifier(Hung(height: height, drawn: drawn)).animation(goesOn, value: height)
    }
  }

  /// Only the height is animated. What's drawn is the new page's at once, so it begins right where the
  /// old one was.
  private struct Hung: GeometryEffect {
    var height: Double
    let drawn: Double
    var animatableData: Double {
      get { height }
      set { height = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
      ProjectionTransform(CGAffineTransform(translationX: 0, y: height - drawn))
    }
  }

  /// The stars. Another page leaves them another sky, so the old ones fade as the new ones come: they were
  /// all in other places in one frame.
  struct StarsView: View {
    let stars: [Element]
    let mask: Outline?
    @Environment(\.goesOn) private var goesOn

    var body: some View {
      ZStack {
        Shapes(elements: stars, mask: mask).equatable()
          .id(goesOn == nil ? 0 : stars.hashValue)
          .transition(.opacity.animation(goesOn))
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
