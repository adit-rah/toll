import ActivityKit
import SwiftUI
import TollCore
import TollLockScreen
import TollUI
import WidgetKit

/// The pause on the Lock Screen and in the Dynamic Island (D159). Started and ended by the app;
/// the countdown runs from the times it was given. Stale past its end (Dusk didn't run to end
/// it), it says the apps locked again.
struct PauseLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: PauseActivityAttributes.self) { context in
      LockScreenPause(pause: context.state.pause, ended: context.isStale)
    } dynamicIsland: { context in
      let pause = context.state.pause
      let ended = context.isStale
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          PauseGlyph(size: 22).padding(.leading, 4)
            .dynamicTypeSize(...LockScreenTextSize.activity)
        }
        DynamicIslandExpandedRegion(.trailing) {
          if !ended {
            PauseCountdown(pause: pause)
              .tollType(.stat, TollColor.label)
              .fixedSize()
              .dynamicTypeSize(...LockScreenTextSize.activity)
          }
        }
        DynamicIslandExpandedRegion(.bottom) {
          PauseWords(pause: pause, ended: ended)
            .frame(maxWidth: .infinity, alignment: .leading)
            .dynamicTypeSize(...LockScreenTextSize.activity)
        }
      } compactLeading: {
        PauseGlyph(size: 15).dynamicTypeSize(...LockScreenTextSize.compact)
      } compactTrailing: {
        if !ended {
          PauseCountdown(pause: pause)
            .font(.caption.monospacedDigit())
            .foregroundStyle(TollColor.label)
            .multilineTextAlignment(.trailing)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: 44)
            .dynamicTypeSize(...LockScreenTextSize.compact)
        }
      } minimal: {
        PauseGlyph(size: 15).dynamicTypeSize(...LockScreenTextSize.compact)
      }
      .keylineTint(TollColor.accent)
    }
  }
}

/// The Lock Screen's banner, on the sky's colours for the Lock Screen's appearance.
private struct LockScreenPause: View {
  let pause: PauseActivity
  let ended: Bool
  @Environment(\.colorScheme) private var scheme

  var body: some View {
    PauseActivityCard(pause: pause, ended: ended)
      .background(PauseActivityBackground(pause: pause))
      .activityBackgroundTint(PauseActivityBackground.tint(pause, dark: scheme == .dark))
      .activitySystemActionForegroundColor(TollColor.label)
  }
}
