import SwiftUI
import TollCore
import TollData
import TollScreenTime
import TollUI

/// Onboarding (D68, #144, D153, D165): Dusk, the deal, Fit Dusk to your sleep, your sleep, the
/// time around it, Screen Time, the apps, home where the phone is, then Ready.
struct SetupFlow: View {
  @State private var model: SetupModel

  init(app: AppModel) {
    _model = State(initialValue: SetupModel(app: app, file: .app, clock: TrialClock()))
  }

  var body: some View {
    SetupFlowContent(model: model)
  }
}

struct SetupFlowContent: View {
  @Bindable var model: SetupModel

  var body: some View {
    NavigationStack(path: $model.path) {
      WelcomeView(model: model)
        .navigationDestination(for: SetupModel.Screen.self) { screen in
          switch screen {
          case .deal(let deal): DealView(model: model, deal: deal)
          case .step(let step): stepView(step)
          }
        }
    }
    .setupProgress(step: model.path.last?.setupStep?.number, of: SetupModel.Step.questions)
    .tint(TollColor.accent)
    // Each step is kept as it's reached, so a closed app goes back where it was (D133).
    .onChange(of: model.path) { model.keep() }
  }

  @ViewBuilder private func stepView(_ step: SetupModel.Step) -> some View {
    switch step {
    case .fit: FitView(model: model)
    case .sleep:
      SleepTimesStep(draft: model.draft) { model.go(.around) }
    case .around:
      AroundStep(draft: model.draft) { model.go(.screenTime) }
    case .screenTime: ScreenTimeView(model: model)
    case .blocklist: BlocklistView(model: model)
    case .home: HomeStepView(model: model)
    case .ready: ReadyView(model: model)
    }
  }
}

/// Dusk (D165): Horizon and the name, then the promise, on Tonight's evening sky (D156), and one
/// button, Get started for someone new and Continue for someone coming back (`SetupEntry`). The
/// deal is the next screen's. Title and line sit centred in the space above the button.
struct WelcomeView: View {
  let model: SetupModel
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    // At accessibility sizes the promise scrolls and the button stays pinned (design §2.1).
    let scrolls = typeSize.isAccessibilitySize
    SkySetupPage(
      sky: .welcome(config: model.app.config), scrolls: scrolls, lowPower: model.app.lowPower
    ) {
      if scrolls {
        promise()
          .padding(.top, TollSpacing.barHeight)
          .padding(.bottom, 24)
      } else {
        VStack(alignment: .leading, spacing: 0) {
          Spacer(minLength: 24)
          // A small phone keeps the words and drops the picture before anything would clip.
          ViewThatFits(in: .vertical) {
            promise()
            promise(picture: false)
          }
          Spacer(minLength: 24)
        }
        .padding(.top, TollSpacing.barHeight)
      }
    } bar: {
      // The words follow what Dusk knows as it learns it (StoreKit, the Keychain); which screen
      // comes next is decided at the tap.
      PrimaryButton(model.entry(now: Date()).button) { model.begin() }
    }
  }

  /// The name beside Horizon, the app icon's art, so the first screen is Dusk's own (D165); a
  /// small phone drops the picture before anything clips, and keeps the name.
  private func promise(picture: Bool = true) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 16) {
        if picture { HorizonMark() }
        Text(Copy.name)
          .tollType(.setupTitle, TollColor.label)
          .keepsSkyClear()
      }
      .padding(.bottom, 28)
      Text(Copy.Setup.welcomeTitle)
        .tollType(.display, TollColor.label)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityAddTraits(.isHeader)
        .keepsSkyClear()
      Text(Copy.Setup.welcomeLine)
        .tollType(.lead, TollColor.label2)
        .fixedSize(horizontal: false, vertical: true)
        .keepsSkyClear()
        .padding(.top, 16)
    }
  }
}

extension Trial.Offer {
  var isFree: Bool {
    switch self {
    case .fresh, .running: true
    case .used, .purchased: false
    }
  }
}
