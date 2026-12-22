import SwiftUI

extension View {
  /// The page's ground. In Light, paper (D167): a faint grain, a little lighter at the top. In Dark,
  /// Night or Increase Contrast, plain `TollColor.bg`.
  public func tollPaperCanvas() -> some View {
    background { PaperCanvasGround() }
  }
}

private struct PaperCanvasGround: View {
  @Environment(\.colorScheme) private var scheme
  @Environment(\.night) private var isNight
  @Environment(\.colorSchemeContrast) private var contrast

  var body: some View {
    if !isNight && scheme == .light && contrast != .increased {
      ZStack {
        TollColor.bg
          .colorEffect(DuskShader.paperGrain(strength: 0.011))
        LinearGradient(
          stops: [
            .init(color: Color(red: 0.99, green: 0.97, blue: 0.93).opacity(0.32), location: 0),
            .init(color: .clear, location: 0.55),
          ],
          startPoint: .top, endPoint: .bottom)
      }
      .ignoresSafeArea()
      .allowsHitTesting(false)
      .accessibilityHidden(true)
    } else {
      TollColor.bg
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
  }
}
