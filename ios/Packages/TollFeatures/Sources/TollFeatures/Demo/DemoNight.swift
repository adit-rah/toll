#if DEBUG
  import SwiftUI
  import TollCore
  import TollScreenTime
  import TollUI

  /// The Night palette in demos (D166): a scenario is drawn in it when its own fixture and clock are
  /// inside the night's lock, as the app decides it. `-black` after a scenario's name draws
  /// Tonight's sky as true black with its stars only (`sky.tonightBlackAtNight`), so both skies can
  /// be rendered side by side.
  extension DemoScenario {
    var night: Bool {
      let now = DemoClock.now(for: self)
      let fixture = DemoFixture(scenario: self, now: now)
      return Palette.at(fixture.state, now: now, calendar: .current) == .night
    }

    static let blackSuffix = "-black"
    static var black: Bool {
      UserDefaults.standard.string(forKey: "TollDemo")?.hasSuffix(blackSuffix) == true
    }

    /// The config a demo's Tonight is built with: the black night sky when asked.
    static var config: TollConfig {
      var config = TollConfig.defaults
      config.sky.tonightBlackAtNight = black
      return config
    }
  }

  /// `shield`: the block screen as iOS 26 lays it out, drawn here because the simulator can't show
  /// it (docs/renders.md): iOS's own dark page and grey capsule, with the picture, the words and
  /// the buttons' colours the extension passes (`ShieldIcon`), for the night's lock at 11:40 pm. A
  /// stand-in for checking colour and contrast, not iOS's exact type or spacing.
  struct DemoShield: View {
    let app: AppModel
    let scenario: DemoScenario

    var body: some View {
      let now = DemoClock.now(for: scenario)
      let fixture = DemoFixture(scenario: scenario, now: now)
      let text = ShieldText(state: fixture.state, naming: [BlockID("sleep")], now: now)
      VStack(spacing: 14) {
        Spacer()
        Image(
          uiImage: ShieldIcon.image(kind: text.kind, left: text.unlocksLeft, max: text.unlocksMax))
        Text(text.title)
          .font(.system(size: 22, weight: .bold))
          .foregroundStyle(Color(uiColor: ShieldIcon.label))
        Text(text.subtitle)
          .font(.system(size: 17))
          .foregroundStyle(Color(uiColor: ShieldIcon.secondaryLabel))
          .multilineTextAlignment(.center)
        Spacer()
        Text(Copy.Shield.neverMind)
          .font(.system(size: 17, weight: .semibold))
          .foregroundStyle(.white)
          .frame(maxWidth: .infinity, minHeight: 50)
          .background(Color(uiColor: ShieldIcon.button), in: Capsule())
        if text.offersDoor {
          Text(Copy.Shield.unlock)
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(Color(uiColor: ShieldIcon.buttonSecondaryLabel))
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Color(red: 0x40 / 255, green: 0x40 / 255, blue: 0x3F / 255), in: Capsule())
        }
      }
      .padding(.horizontal, 24)
      .padding(.bottom, 24)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(Color(red: 0x22 / 255, green: 0x22 / 255, blue: 0x22 / 255))
      .ignoresSafeArea(edges: .top)
    }
  }
#endif
