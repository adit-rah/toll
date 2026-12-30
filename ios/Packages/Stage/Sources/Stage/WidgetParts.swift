#if canImport(SwiftUI)
  import Look
  import Promises
  import StageRules
  import SwiftUI

  /// A widget as it will look. The app draws it with the widget's own face.
  struct WidgetView: View {
    let message: Message
    let wide: Bool
    let context: Context

    /// About what iPhone gives a widget on the Home Screen.
    private static let corner = 22.0

    var body: some View {
      context.widget(message)
        .frame(width: wide ? nil : StageNumbers.sample)
        .frame(maxWidth: wide ? .infinity : nil)
        .frame(height: Fit.sampleHeight(screen: context.screen))
        .clipShape(RoundedRectangle(cornerRadius: Self.corner, style: .continuous))
        .accessibilityElement(children: .combine)
    }
  }
#endif
