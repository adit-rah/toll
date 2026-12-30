#if canImport(SwiftUI)
  import Look
  import SwiftUI
  import Words

  /// The app's name as it sits on a shared window. It's part of a picture, so it's one size.
  public struct ShareMark: View {
    public init() {}

    private static let under = 24.0

    public var body: some View {
      Text(AppName.current.text)
        .typeStyle(.heading)
        .foregroundStyle(.white)
        .dynamicTypeSize(.large)
        .padding(.bottom, Self.under)
        .accessibilityHidden(true)
    }
  }
#endif
