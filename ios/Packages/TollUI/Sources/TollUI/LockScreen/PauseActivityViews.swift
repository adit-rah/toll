import SwiftUI
import TollCore

/// The largest text each Lock Screen surface takes (D159). iOS gives them fixed room: the
/// activity's banner and the Island's expanded view at most 160 pt high, its compact sides a few
/// dozen points, the rectangular widget about 170 × 76 pt. Past these, words would be cut, so they
/// stop growing there and shrink to fit what's left; VoiceOver reads them whole at any size.
public enum LockScreenTextSize {
  public static let activity = DynamicTypeSize.accessibility1
  public static let compact = DynamicTypeSize.xxLarge
  public static let widget = DynamicTypeSize.xxLarge
}

/// The pause's Live Activity on the Lock Screen (D159): the lock, "Apps open 11:41 pm – 11:51 pm"
/// in the wait or "Locks again at 11:51 pm" once open, "Pause", and the countdown to the apps
/// locking again, on Tonight's warm sky. No block's name: anyone holding the phone can read it.
/// The widget extension draws it; the app draws it too, for its renders. Once its end has passed
/// with Dusk closed (`ended`), it says the apps locked again, with no countdown.
public struct PauseActivityCard: View {
  let pause: PauseActivity
  let ended: Bool

  public init(pause: PauseActivity, ended: Bool) {
    self.pause = pause
    self.ended = ended
  }

  public var body: some View {
    HStack(alignment: .center, spacing: 12) {
      PauseGlyph(size: 22)
      PauseWords(pause: pause, ended: ended)
      Spacer(minLength: 8)
      if !ended {
        PauseCountdown(pause: pause)
          .tollType(.stat, TollColor.label)
          .fixedSize()
      }
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 14)
    .dynamicTypeSize(...LockScreenTextSize.activity)
  }
}

/// The lock, in the accent's amber: the glyph the pause's words lead with.
public struct PauseGlyph: View {
  let size: CGFloat

  public init(size: CGFloat) {
    self.size = size
  }

  public var body: some View {
    Image(symbol: .blocked)
      .tollGlyph(size, weight: .semibold, relativeTo: .headline)
      .foregroundStyle(TollColor.accent)
      .accessibilityHidden(true)
  }
}

/// "Apps open 11:41 pm – 11:51 pm" or "Locks again at 11:51 pm" over "Pause", read as one
/// sentence.
public struct PauseWords: View {
  let pause: PauseActivity
  let ended: Bool

  public init(pause: PauseActivity, ended: Bool) {
    self.pause = pause
    self.ended = ended
  }

  public var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(ended ? pause.endedTitle() : pause.title())
        .tollType(.rowTitle, TollColor.label)
        .lineLimit(2)
        .minimumScaleFactor(0.7)
      Text(pause.subtitle)
        .tollType(.detail, TollColor.label2)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(ended ? pause.endedTitle() : pause.spoken())
  }
}

/// Counted by iOS from the times the activity was given (`PauseActivity.countdown`): to the apps
/// locking again, in the wait and open, so it's true whether or not Dusk runs. Nothing has to wake
/// Dusk for it.
public struct PauseCountdown: View {
  let pause: PauseActivity

  public init(pause: PauseActivity) {
    self.pause = pause
  }

  public var body: some View {
    Text(timerInterval: pause.countdown, countsDown: true, showsHours: false)
      .monospacedDigit()
      .lineLimit(1)
      .accessibilityLabel(pause.countdownSpoken)
      .accessibilityValue(
        Text(timerInterval: pause.countdown, countsDown: true, showsHours: false))
  }
}

/// Tonight's warm sky behind the activity in Dark (D145), its colours for the hour the pause is in.
/// Light has no sky (D167): the activity is on the page's own colour there.
public struct PauseActivityBackground: View {
  let pause: PauseActivity
  @Environment(\.colorScheme) private var scheme

  public init(pause: PauseActivity) {
    self.pause = pause
  }

  public var body: some View {
    if let stops = Self.stops(pause, dark: scheme == .dark) {
      let top = stops.map(\.at).max() ?? 1
      LinearGradient(
        stops: stops.map {
          Gradient.Stop(color: $0.colour, location: top > 0 ? $0.at / top : 0)
        },
        startPoint: .top, endPoint: .bottom)
    } else {
      TollColor.bg
    }
  }

  /// The sky's lowest colour: iOS's tint behind the activity, where the gradient doesn't reach.
  public static func tint(_ pause: PauseActivity, dark: Bool) -> Color {
    stops(pause, dark: dark)?.last?.colour ?? TollColor.bg
  }

  /// The hour's colours, never the night's black: that is for the app's own screen (D166).
  private static func stops(_ pause: PauseActivity, dark: Bool) -> [TonightSkyColor.Stop]? {
    let light = TonightSky.Light(at: pause.opensAt, calendar: .current)
    return TonightSkyColor.hour(light, dark: dark)?.stops
  }
}
