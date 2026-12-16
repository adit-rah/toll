import SwiftUI
import TollCore
import TollUI

/// The purchase (the canvas's Purchase sheet and its outcomes, `PurchasePageView`): what the free
/// nights did, the choice of Legacy Edition or Monthly at StoreKit's prices (D163), what both
/// keep, the subscription's terms, and a plain Not now (D133). Opens from the free nights' pill,
/// Tonight's Turn Dusk back on, Settings and Welcome's Buy it now (D33). Closing Apple's payment
/// sheet changes nothing here.
struct PurchaseSheet: View {
  let model: AppModel
  /// Tonight's facts about the free nights; nil over Welcome, before they've started.
  let home: HomeSnapshot?
  /// Over Welcome (D133): bought, it closes and setup goes on; any other answer is said here first.
  var overWelcome = false
  /// The App Store answered something here: over Welcome, closing then goes on to setup.
  var answered: () -> Void = {}
  @Environment(\.dismiss) private var dismiss
  @State private var working = false
  @State private var outcome: PurchasePage?
  @State private var selected: StoreProduct?
  /// Legacy Edition bought here with Monthly still renewing: the bought page says so (D163).
  @State private var boughtBesideMonthly = false
  @Environment(\.dynamicTypeSize) private var typeSize
  /// The offer's height, kept by its outcomes: buying or restoring swaps the content in place and the
  /// sheet doesn't move. Taller than the board's 674 since D163, for the choice and its terms.
  static let height: CGFloat = 744
  /// How far the link under the button reaches into the indicator's space (design §2.1). Every page
  /// has a link or its room, so every page's button sits on the main button's line (#135).
  static let linkOverhang: CGFloat = 14

  init(
    model: AppModel, home: HomeSnapshot?, overWelcome: Bool = false,
    outcome: PurchasePage? = nil, selected: StoreProduct? = nil,
    boughtBesideMonthly: Bool = false, answered: @escaping () -> Void = {}
  ) {
    self.model = model
    self.home = home
    self.overWelcome = overWelcome
    self.answered = answered
    _outcome = State(initialValue: outcome)
    _selected = State(initialValue: selected)
    _boughtBesideMonthly = State(initialValue: boughtBesideMonthly)
  }

  /// The prices are read as StoreKit gives them, so the options fill in without moving.
  private var choice: PurchaseChoice {
    PurchaseChoice(trial: model.state.trial, prices: model.prices, selected: selected)
  }

  /// The free nights' facts, while nothing is paid for: a subscriber buying Legacy Edition has
  /// nothing to count.
  private var freeNights: TollCore.FreeNights? {
    model.state.trial.paid(at: model.now, config: model.config) ? nil : home?.freeNights
  }

  /// The offer and its outcomes crossfade in place (design §2.5). The stack stays while they come
  /// and go, so it carries the animation; on a Group it would land on each new page, which can't
  /// animate its own arrival.
  var body: some View {
    ZStack {
      Group { page }.transition(Motion.pageSwap)
    }
    .animation(Motion.movement, value: outcome)
  }

  @ViewBuilder private var page: some View {
    if let outcome {
      PurchasePageView(
        page: outcome, height: Self.height, pendingLine: pendingLine,
        nights: model.config.trial.nights, working: working,
        monthlyStillOn: boughtBesideMonthly,
        buy: { Task { await buy() } }, restore: { Task { await restore() } },
        manage: { Task { await model.manageSubscriptions() } },
        close: { dismiss() }, back: { if overWelcome { dismiss() } else { self.outcome = nil } }
      )
      // Each page its own view, so one page to the next crossfades as the offer to a page does.
      .id(outcome)
    } else {
      offer
    }
  }

  /// Ask to Buy's line, by where the free nights are: not started over Welcome, running, or over.
  private var pendingLine: String {
    if overWelcome, model.state.trial.start == nil { return Copy.Purchase.pendingSetupBody }
    return model.state.trial.entitled ? Copy.Purchase.pendingTrialBody : Copy.Purchase.pendingBody
  }

  /// At the default sizes the offer fits the sheet without scrolling, so the subscription's terms
  /// and links are seen whole above the button (3.1.2) and nothing sits cut under it: it drops the
  /// free nights' counts, then the footnote, then Monthly's own option while it's the person's (the
  /// warning under the choice still says Monthly keeps renewing), before it scrolls. At accessibility sizes it scrolls,
  /// with what the button buys among it, and the button stays pinned (§2.1).
  private var offer: some View {
    let choice = choice
    let large = typeSize.isAccessibilitySize
    return SheetPage(height: Self.height, overhang: Self.linkOverhang, scrolls: large) {
      if large {
        offerBody(choice, stats: true, footnote: true)
      } else {
        ViewThatFits(in: .vertical) {
          offerBody(choice, stats: true, footnote: true)
          offerBody(choice, stats: false, footnote: true)
          offerBody(choice, stats: false, footnote: false)
          offerBody(choice, stats: false, footnote: false, current: false)
          ScrollView { offerBody(choice, stats: true, footnote: true).padding(.bottom, 24) }
            .scrollBounceBehavior(.basedOnSize)
        }
      }
    } actions: {
      if !large { summary(choice).padding(.bottom, 12) }
      PrimaryButton(choice.button) { Task { await buy() } }.disabled(working)
      // A plain way out beside the restore, the same size and weight (D133): a swipe isn't one
      // everyone finds, and at accessibility sizes the sheet fills the screen.
      HStack(spacing: 0) {
        if !large { restoreLink }
        QuietButton(Copy.Purchase.notNow, type: .smallQuiet) { dismiss() }
          .frame(maxWidth: .infinity)
      }
    }
  }

  private func offerBody(
    _ choice: PurchaseChoice, stats: Bool, footnote: Bool, current: Bool = true
  ) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      if let free = freeNights {
        Text(Copy.Purchase.eyebrow).tollType(.eyebrow, TollColor.label2)
        // How much of the free nights is gone, as the pill draws it and says it (#77, the audit).
        FreeNights(
          used: free.bars.filter { $0.night != .ahead }.count, total: free.bars.count,
          tonight: home?.pill.map { $0.night - 1 },
          spoken: home?.pill?.text ?? Copy.Purchase.eyebrow
        )
        .padding(.top, 8)
      }
      Text(Copy.Purchase.title)
        .tollType(TollType(size: 34, lineHeight: 40, weight: .semibold, style: .largeTitle))
        .foregroundStyle(TollColor.label)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityAddTraits(.isHeader)
        .padding(.top, freeNights == nil ? 0 : 8)
      if stats { PurchaseStats(free: freeNights) }
      PlanOptions(choice: choice, current: current) { selected = $0 }.padding(.top, 22)
      // Before buying Legacy Edition with Monthly on: it doesn't cancel Monthly (D163).
      if choice.warns {
        NoteCard(Copy.Purchase.monthlyStaysOn, symbol: .subscription) {
          Button(Copy.Plans.manage) { Task { await model.manageSubscriptions() } }
            .buttonStyle(QuietButtonStyle(tone: .accent, type: .link))
            .frame(minHeight: TollSpacing.minTapTarget)
        }
        .padding(.top, 12)
      }
      // The subscription's terms come straight under the choice (3.1.2).
      if typeSize.isAccessibilitySize { summary(choice).padding(.top, 22) }
      PurchaseTerms(prices: model.prices).padding(.top, typeSize.isAccessibilitySize ? 12 : 16)
      // What either keeps, and what happens without: while nothing is paid for.
      if footnote, !model.state.trial.paid(at: model.now, config: model.config) {
        PurchaseFootnote().padding(.top, 10)
      }
      // At accessibility sizes the two links wouldn't share a line, so Restore scrolls with the
      // terms and Not now keeps the link's place under the main button, as on every outcome (D133).
      if typeSize.isAccessibilitySize { restoreLink.padding(.top, 8) }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  /// What the main button buys, beside it (3.1.2): the name, the price, and that Monthly renews.
  private func summary(_ choice: PurchaseChoice) -> some View {
    Text(Copy.Purchase.summary(choice.selected, model.prices))
      .tollType(.body, TollColor.label)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .center)
      .multilineTextAlignment(.center)
  }

  private var restoreLink: some View {
    QuietButton(Copy.Purchase.restore, type: .smallQuiet) { Task { await restore() } }
      .frame(maxWidth: .infinity)
      .disabled(working)
  }

  private func buy() async {
    let product = choice.selected
    let beside = choice.monthlyStaysOn && product == .legacy
    working = true
    defer { working = false }
    let result = await model.buy(product)
    if result != .cancelled { answered() }
    // Over Welcome, bought goes straight on to setup (#144); anything else is said first (D133).
    if overWelcome, PurchasePage.welcome(result) == nil {
      if result == .purchased { dismiss() }
      return
    }
    if let page = PurchasePage(result) {
      boughtBesideMonthly = beside && page == .purchased
      outcome = page
    }
  }

  private func restore() async {
    working = true
    defer { working = false }
    let result = await model.restore()
    if result != .cancelled { answered() }
    if overWelcome, result == .restored { return dismiss() }
    if let page = PurchasePage(result) { outcome = page }
  }
}
