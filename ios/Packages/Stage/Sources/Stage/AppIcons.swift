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
    /// Every one of the apps in a row of its own, as `AppRowLook` draws it.
    @Entry public var appRows: (@MainActor (AppsOf, AppRowLook) -> AnyView)?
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
          ForEach(0..<max(0, shown), id: \.self) {
            StandInIcon(
              sign: StageNumbers.standInIcons[$0 % StageNumbers.standInIcons.count],
              size: size.size, context: context)
          }
        }
        .accessibilityHidden(true)
      }
    }
  }

  private struct StandInIcon: View {
    let sign: String
    let size: Double
    let context: Context

    /// Of the size, what the sign in it takes.
    private static let share = 0.44

    var body: some View {
      RoundedRectangle(cornerRadius: size * Metrics.AppIcon.corner, style: .continuous)
        .fill(context.palette.block.color)
        .frame(width: size, height: size)
        .overlay {
          Image(systemName: sign)
            .font(.system(size: size * Self.share, weight: .semibold))
            .foregroundStyle(context.secondInk)
        }
    }
  }

  /// How a list of apps looks. iPhone's own names and icons go into it, and the app never learns which
  /// they are.
  @MainActor public struct AppRowLook {
    public static let icon = 36.0
    private static let height = 64.0

    let context: Context

    public func row(_ index: Int, icon: some View, name: some View) -> some View {
      HStack(spacing: Metrics.Row.between) {
        icon.accessibilityHidden(true)
        // The name iPhone draws is in its own font, as heavy as ours.
        name.font(.body.weight(.medium)).multilineTextAlignment(.leading)
        Spacer(minLength: 0)
      }
      .padding(.vertical, Metrics.Space.close)
      .frame(minHeight: Self.height)
      .endsOne(context.text.isAccessibility)
      .lineOver(index, context)
      .accessibilityElement(children: .combine)
    }

    public func none(_ words: Phrase) -> some View {
      Say(words, .lead).foregroundStyle(context.secondInk)
    }
  }

  struct AppRowsView: View {
    let apps: AppsOf
    let context: Context
    @Environment(\.appRows) private var rows

    var body: some View {
      let look = AppRowLook(context: context)
      if let rows {
        rows(apps, look)
      } else {
        VStack(spacing: 0) {
          ForEach(Array(StageWords().madeUpApps.enumerated()), id: \.offset) { index, name in
            look.row(
              index,
              icon: StandInIcon(
                sign: StageNumbers.standInSigns[index], size: AppRowLook.icon, context: context),
              name: Say(name, .name))
          }
        }
      }
    }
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
