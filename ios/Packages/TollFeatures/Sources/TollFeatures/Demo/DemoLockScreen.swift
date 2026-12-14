#if DEBUG
  import SwiftUI
  import TollCore
  import TollUI

  /// The Lock Screen (D159), drawn inside the app: the simulator's renders can't show a Live
  /// Activity or a widget, so the same views are laid out here at their sizes on iOS. The pause's
  /// Lock Screen banner, the Dynamic Island expanded and compact, and the widget for each of
  /// Tonight's states from the demo's own fixtures, rectangular and inline. On a phone iOS tints
  /// the widget; here it's drawn in the page's colours.
  struct DemoLockScreen: View {
    let scenario: DemoScenario

    /// Opened 48 seconds ago, on the real clock, so the countdown runs as it would.
    private var pause: PauseActivity {
      let opens = Date().addingTimeInterval(-48)
      return PauseActivity(
        id: "demo", block: nil, opensAt: opens,
        endsAt: opens.addingTimeInterval(TimeInterval(TollConfig.defaults.door.minutes * 60)))
    }

    private var ended: Bool { scenario == .lockScreenEnded }

    /// Tonight's states, each at its own demo time.
    private var lines: [LockScreenLine] {
      [DemoScenario.homeEvening, .homeBlocked, .homePauseOpen, .homeDay, .homeAway].map { shown in
        let now = DemoClock.now(for: shown)
        let fixture = DemoFixture(scenario: shown, now: now)
        return LockScreenLine(fixture.state, now: now, calendar: .current)
      }
    }

    var body: some View {
      ScrollView {
        VStack(spacing: 16) {
          PauseActivityCard(pause: pause, ended: ended)
            .background(PauseActivityBackground(pause: pause))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
          island
          LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 12)], spacing: 12) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
              LockScreenLineView(line: line, shape: .rectangular)
                .padding(8)
                .frame(width: 172, height: 76, alignment: .leading)
                .background(
                  TollColor.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
          }
          VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
              LockScreenLineView(line: line, shape: .inline)
                .tollType(.detail, TollColor.label)
                .lineLimit(1)
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(TollColor.label)
        .padding(16)
      }
      .background(TollColor.bg.ignoresSafeArea())
    }

    /// The Dynamic Island is always dark: expanded, then compact.
    private var island: some View {
      VStack(spacing: 12) {
        VStack(alignment: .leading, spacing: 10) {
          HStack {
            PauseGlyph(size: 22)
            Spacer()
            if !ended {
              PauseCountdown(pause: pause)
                .tollType(.stat, TollColor.label)
                .fixedSize()
            }
          }
          PauseWords(pause: pause, ended: ended)
        }
        .dynamicTypeSize(...LockScreenTextSize.activity)
        .padding(18)
        .background(.black, in: RoundedRectangle(cornerRadius: 40, style: .continuous))
        HStack {
          PauseGlyph(size: 15)
          Spacer()
          if !ended {
            PauseCountdown(pause: pause)
              .font(.caption.monospacedDigit())
              .foregroundStyle(TollColor.label)
              .multilineTextAlignment(.trailing)
              .minimumScaleFactor(0.6)
              .frame(maxWidth: 44)
          }
        }
        .dynamicTypeSize(...LockScreenTextSize.compact)
        .padding(.horizontal, 14)
        .frame(width: 250, height: 37)
        .background(.black, in: Capsule())
      }
      .environment(\.colorScheme, .dark)
    }
  }
#endif
