#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  extension EnvironmentValues {
    /// Draws apps' icons, as many as it's asked for, each named for VoiceOver. Only iPhone can, so
    /// without it stand-ins hold their places.
    @Entry public var appIcons: (@MainActor (AppsOf, Int) -> AnyView)?
  }

  /// The one place an app is drawn.
  struct AppIcons: View {
    let shown: Int
    var apps = AppsOf.night
    let context: Context
    @Environment(\.appIcons) private var icons

    private static let (side, corner) = (28.0, 7.0)

    var body: some View {
      if let icons {
        icons(apps, shown)
      } else {
        HStack(spacing: Metrics.Space.tight) {
          ForEach(0..<max(0, shown), id: \.self) { standIn($0) }
        }
        .accessibilityHidden(true)
      }
    }

    private func standIn(_ index: Int) -> some View {
      RoundedRectangle(cornerRadius: Self.corner, style: .continuous)
        .fill(context.palette.cardLine.color)
        .frame(width: Self.side, height: Self.side)
        .overlay {
          Image(systemName: StageNumbers.standInIcons[index % StageNumbers.standInIcons.count])
            .font(.system(size: StageNumbers.standInGlyph, weight: .semibold))
            .foregroundStyle(context.ink)
        }
    }
  }

  struct AppNamesView: View {
    let shown: Int
    let more: Phrase?
    let apps: AppsOf
    let context: Context

    var body: some View {
      HStack(spacing: Metrics.Space.close) {
        AppIcons(shown: shown, apps: apps, context: context)
        if let more { Say(more, .small).foregroundStyle(context.secondInk) }
      }
    }
  }
#endif
