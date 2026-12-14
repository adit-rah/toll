import SwiftUI
import TollCore
import TollScreenTime
import TollUI

/// Onboarding (D68, #144, D153): Welcome, Fit Dusk to your sleep, your sleep, the time around it,
/// Screen Time, the apps, home where the phone is, then Ready.
struct SetupFlow: View {
  @State private var model: SetupModel

  init(app: AppModel) {
    _model = State(initialValue: SetupModel(app: app, file: .app))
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
        .navigationDestination(for: SetupModel.Step.self) { step in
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
    .setupProgress(step: model.path.last?.number, of: SetupModel.Step.questions)
    .tint(TollColor.accent)
    // Each step is kept as it's reached, so a closed app opens where it was (D133).
    .onChange(of: model.path) { model.keep() }
  }
}

/// Welcome: the promise, then the whole deal before anything else (P-1, D7). Title and line sit
/// centred in the space above the offer, as on the board.
struct WelcomeView: View {
  let model: SetupModel
  @State private var restoring = false
  /// A restore that found nothing, or got no answer (#201).
  @State private var restoreAnswer: RestoreOutcome?
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    let offer = model.offer(now: Date())
    Group {
      // At accessibility sizes the promise and the offer scroll and the button stays pinned
      // (design §2.1); otherwise they wouldn't fit and the button would sit below the screen.
      // Only the button: with the two links pinned too, an iPhone SE showed one word of the
      // promise above them (`PinnedBar`, D139). The links end the scrolling page.
      if typeSize.isAccessibilitySize {
        ScrollView {
          VStack(alignment: .leading, spacing: 0) {
            promise()
            OfferCard(offer: offer, price: model.app.price, nights: model.app.config.trial.nights)
              .padding(.top, 24)
            links(offer).frame(maxWidth: .infinity).padding(.top, 16)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .tollGutter()
          .padding(.top, TollSpacing.barHeight)
          .padding(.bottom, 24)
        }
        .background(TollColor.bg)
        .tollBottomBar { main(offer) }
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
        .tollGutter()
        .padding(.top, TollSpacing.barHeight)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(TollColor.bg)
        .tollBottomBar(endsWithLink: true) {
          VStack(spacing: 0) {
            OfferCard(offer: offer, price: model.app.price, nights: model.app.config.trial.nights)
              .padding(.bottom, 16)
            actions(offer)
          }
        }
      }
    }
    .toolbar(.hidden, for: .navigationBar)
    .sheet(
      isPresented: Binding(
        get: { model.buyPage != nil }, set: { if !$0 { model.buyPage = nil } }),
      onDismiss: { model.boughtOrNot() }
    ) {
      if let page = model.buyPage { WelcomeBuySheet(model: model, page: page) }
    }
    .sheet(
      isPresented: Binding(get: { restoreAnswer != nil }, set: { if !$0 { restoreAnswer = nil } })
    ) {
      if let restoreAnswer {
        RestoreSheet(outcome: restoreAnswer, restore: { await model.app.restore() }) {}
      }
    }
  }

  private func promise(picture: Bool = true) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      if picture { WelcomePicture().padding(.bottom, 28) }
      Text(Copy.Setup.welcomeTitle)
        .tollType(.display, TollColor.label)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityAddTraits(.isHeader)
      Text(Copy.Setup.welcomeLine)
        .tollType(.lead, TollColor.label2)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 16)
    }
  }

  @ViewBuilder private func actions(_ offer: Trial.Offer) -> some View {
    VStack(spacing: 0) {
      main(offer)
      links(offer)
    }
  }

  private func main(_ offer: Trial.Offer) -> some View {
    PrimaryButton(
      offer.isFree ? Copy.Fit.start(nights: model.app.config.trial.nights) : Copy.Setup.setUp
    ) { model.go(.fit) }
  }

  @ViewBuilder private func links(_ offer: Trial.Offer) -> some View {
    VStack(spacing: 0) {
      // The whole purchase, quieter, under the free nights (#144): bought or not, setup goes on,
      // after saying any answer but bought (D133). Once bought, its room stays, so a restore found
      // here moves nothing (#135).
      if offer != .purchased {
        QuietButton(Copy.Fit.buyNow(model.app.price)) {
          Task { await model.buyNow() }
        }
        .disabled(model.buying || restoring)
      } else {
        LinkRoom()
      }
      // Found, the card says Purchased and setup goes on from the button; otherwise a sheet says
      // whether none was found or the App Store didn't answer (#46, #201), over Welcome. Once bought
      // the link keeps its room, so the button stays put.
      QuietButton(Copy.Setup.restore, type: .smallQuiet) {
        Task {
          restoring = true
          let answer = await model.app.restore()
          restoreAnswer = answer == .nothingFound || answer == .unanswered ? answer : nil
          restoring = false
        }
      }
      .disabled(restoring || offer == .purchased)
      .opacity(offer == .purchased ? 0 : 1)
    }
  }
}

/// What Dusk does, before a word is read (#76): the night's moon with a lock on it, the two
/// symbols Tonight and the strip use for sleep and locked apps.
private struct WelcomePicture: View {
  var body: some View {
    Image(symbol: .sleep).unredacted()
      .font(.system(size: 34, weight: .medium))
      .foregroundStyle(TollColor.accent)
      .frame(width: 80, height: 80)
      .background(TollColor.accentSoft, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
      .overlay(alignment: .bottomTrailing) {
        Image(symbol: .blocked).unredacted()
          .font(.system(size: 14, weight: .bold))
          .foregroundStyle(TollColor.accent)
          .frame(width: 30, height: 30)
          .background(TollColor.surface, in: Circle())
          .overlay(Circle().strokeBorder(TollColor.bg, lineWidth: 3))
          .offset(x: 8, y: 8)
      }
      .accessibilityHidden(true)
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

/// "7 nights free · Then $9.99 once. No subscription. No account.", or what this phone or Apple
/// ID already used or bought (#46, D78). The price is StoreKit's, nil until it answers.
private struct OfferCard: View {
  let offer: Trial.Offer
  let price: String?
  let nights: Int

  private var title: String {
    switch offer {
    case .fresh, .running: Copy.Setup.offerTitle(nights: nights)
    case .used: Copy.Setup.offerUsedTitle
    case .purchased: Copy.Setup.offerPurchasedTitle
    }
  }

  private var detail: String {
    switch offer {
    case .fresh, .running: Copy.Setup.offerDetail(price: price)
    case .used(let ended):
      Copy.Setup.offerUsedDetail(
        ended.formatted(.dateTime.month(.abbreviated).day()), price: price)
    case .purchased: Copy.Setup.offerPurchasedDetail
    }
  }

  var body: some View {
    HStack(spacing: TollSpacing.rowGap) {
      IconTile(offer == .purchased ? .purchased : .sleep, size: .large)
      VStack(alignment: .leading, spacing: 0) {
        Text(title)
          .tollType(TollType(size: 16, lineHeight: 21, weight: .semibold, style: .callout))
          .foregroundStyle(TollColor.label)
        Text(detail)
          .tollType(TollType(size: 14, lineHeight: 20, weight: .regular, style: .subheadline))
          .foregroundStyle(TollColor.label2)
        // The deal as a shape before the first tap: a week of free nights, none used (#77).
        if case .fresh = offer {
          FreeNights(used: 0, total: nights, spoken: title).padding(.top, 6)
        }
      }
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(TollSpacing.cardPadding)
    .tollSurface()
    .accessibilityElement(children: .combine)
  }
}
