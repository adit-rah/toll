#if canImport(SwiftUI)
  import Look
  import Pages
  import Promises
  import StageRules
  import SwiftUI

  extension EnvironmentValues {
    /// Draws apps' icons, as many as it's asked for, each named for VoiceOver. Only iPhone can, so
    /// without it stand-ins hold their places.
    @Entry public var appIcons:
      (@MainActor (AppsOf, Int, _ size: Double, _ between: Double) -> AnyView)?
  }

  /// The one place an app is drawn: small in a row, larger in a line of their own.
  struct AppIcons: View {
    let shown: Int
    var apps = AppsOf.night
    var large = false
    let context: Context
    @Environment(\.appIcons) private var icons

    private var size: (size: Double, between: Double) {
      large ? Metrics.AppIcon.large : Metrics.AppIcon.small
    }

    var body: some View {
      if let icons {
        icons(apps, shown, size.size, size.between)
      } else {
        HStack(spacing: size.between) {
          ForEach(0..<max(0, shown), id: \.self) { standIn($0) }
        }
        .accessibilityHidden(true)
      }
    }

    private func standIn(_ index: Int) -> some View {
      RoundedRectangle(cornerRadius: size.size * Metrics.AppIcon.corner, style: .continuous)
        .fill(context.palette.outline.color)
        .frame(width: size.size, height: size.size)
        .overlay {
          Image(systemName: StageNumbers.standInIcons[index % StageNumbers.standInIcons.count])
            .font(.system(size: size.size * Self.sign, weight: .semibold))
            .foregroundStyle(context.secondInk)
        }
    }

    /// Of the size, what the sign in it takes.
    private static let sign = 0.44
  }

  struct AppNamesView: View {
    let shown: Int
    let more: Phrase?
    let apps: AppsOf
    let context: Context

    var body: some View {
      HStack(spacing: Metrics.Row.between) {
        AppIcons(shown: shown, apps: apps, large: true, context: context)
        if let more { Say(more, .small).foregroundStyle(context.secondInk) }
      }
    }
  }
#endif
