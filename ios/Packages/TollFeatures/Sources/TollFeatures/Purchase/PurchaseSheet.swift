import SwiftUI
import TollCore
import TollData
import TollUI

/// The purchase (the canvas's Purchase sheet and its outcomes, `PurchasePageView`): what the free
/// nights did, what buying keeps, the price once, and a plain Not now (D133). Opens only from the
/// last-day pill, Tonight's Turn Dusk back on and Settings (D33). Closing Apple's payment sheet
/// changes nothing here.
struct PurchaseSheet: View {
  let model: AppModel
  let home: HomeSnapshot
  @Environment(\.dismiss) private var dismiss
  @State private var working = false
  @State private var outcome: PurchasePage?
  @Environment(\.dynamicTypeSize) private var typeSize
  /// The offer's height, kept by its outcomes: buying or restoring swaps the content in place and the
  /// sheet doesn't move.
  static let height: CGFloat = 674
  /// How far the link under the button reaches into the indicator's space (design §2.1). Every page
  /// has a link or its room, so every page's button sits on "Keep it"'s line (#135).
  static let linkOverhang: CGFloat = 14

  init(model: AppModel, home: HomeSnapshot, outcome: PurchasePage? = nil) {
    self.model = model
    self.home = home
    _outcome = State(initialValue: outcome)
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
        page: outcome, height: Self.height,
        pendingLine: model.state.trial.entitled
          ? Copy.Purchase.pendingTrialBody : Copy.Purchase.pendingBody,
        nights: model.config.trial.nights, working: working,
        buy: { Task { await buy() } }, restore: { Task { await restore() } },
        close: { dismiss() }, back: { self.outcome = nil }
      )
      // Each page its own view, so one page to the next crossfades as the offer to a page does.
      .id(outcome)
    } else {
      offer
    }
  }

  private var offer: some View {
    SheetPage(height: Self.height, overhang: Self.linkOverhang) {
      Text(Copy.Purchase.eyebrow).tollType(.eyebrow, TollColor.label2)
      // How much of the free nights is gone, as the pill draws it and says it (#77, the audit).
      if let free = home.freeNights {
        FreeNights(
          used: free.bars.filter { $0.night != .ahead }.count, total: free.bars.count,
          tonight: home.pill.map { $0.night - 1 }, spoken: home.pill?.text ?? Copy.Purchase.eyebrow
        )
        .padding(.top, 8)
      }
      Text(Copy.Purchase.title)
        .tollType(TollType(size: 34, lineHeight: 40, weight: .semibold, style: .largeTitle))
        .foregroundStyle(TollColor.label)
        .accessibilityAddTraits(.isHeader)
        .padding(.top, 8)
      // The free nights only, frozen once they've ended (#48). Counts, never "5 of 7", and no
      // zeros: a shortfall isn't shown (D65), least of all when asking for money (the audit).
      let nights = home.freeNights?.nightsBlocked ?? 0
      let choseSleep = home.freeNights?.timesStopped ?? 0
      if nights > 0 || choseSleep > 0 {
        AdaptiveStack(spacing: 12) {
          if nights > 0 {
            Stat(value: "\(nights)", label: Copy.Home.nightsLabel(nights), symbol: .sleep)
          }
          if choseSleep > 0 {
            Stat(
              value: "\(choseSleep)", label: Copy.Home.putDownLabel(choseSleep), symbol: .phoneDown)
          }
        }
        .padding(.vertical, TollSpacing.statsCardVertical)
        .padding(.horizontal, TollSpacing.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
          TollColor.surfaceRaised,
          in: RoundedRectangle(cornerRadius: TollRadius.card, style: .continuous)
        )
        .padding(.top, 22)
      }
      VStack(alignment: .leading, spacing: 0) {
        ForEach(Copy.Purchase.benefits, id: \.self) { benefit in
          HStack(spacing: 12) {
            Image(symbol: .done).unredacted()
              .font(.system(size: 15, weight: .bold))
              .foregroundStyle(TollColor.accent)
              .frame(width: 18)
              .accessibilityHidden(true)
            Text(benefit)
              .tollType(TollType(size: 16, lineHeight: 21, weight: .regular, style: .callout))
              .foregroundStyle(TollColor.label)
          }
          .frame(minHeight: 32)
        }
      }
      .padding(.top, 22)
      // At accessibility sizes the price scrolls, so "Keep it" stays pinned (§2.1). The terms
      // scroll at every size: out of the bar, "Keep it" and the outcomes' buttons share one line,
      // each over a link's room (#135).
      if typeSize.isAccessibilitySize { price.padding(.top, 22) }
      footnote.padding(.top, typeSize.isAccessibilitySize ? 8 : 22)
      // At accessibility sizes the two links wouldn't share a line, so Restore scrolls with the
      // terms and Not now keeps the link's place under "Keep it", as on every outcome (D133).
      if typeSize.isAccessibilitySize { restoreLink.padding(.top, 8) }
    } actions: {
      if !typeSize.isAccessibilitySize { price.padding(.bottom, 14) }
      PrimaryButton(Copy.Purchase.keep) { Task { await buy() } }.disabled(working)
      // A plain way out beside the restore, the same size and weight (D133): a swipe isn't one
      // everyone finds, and at accessibility sizes the sheet fills the screen.
      HStack(spacing: 0) {
        if !typeSize.isAccessibilitySize { restoreLink }
        QuietButton(Copy.Purchase.notNow, type: .smallQuiet) { dismiss() }
          .frame(maxWidth: .infinity)
      }
    }
  }

  private var restoreLink: some View {
    QuietButton(Copy.Purchase.restore, type: .smallQuiet) { Task { await restore() } }
      .frame(maxWidth: .infinity)
      .disabled(working)
  }

  /// StoreKit's price, or words in its place on the same line until it answers, so nothing moves
  /// when it does.
  private var price: some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      Text(model.price ?? Copy.Purchase.onePurchase)
        .tollType(
          TollType(size: 34, lineHeight: 40, weight: .semibold, style: .largeTitle, tabular: true)
        )
        .foregroundStyle(TollColor.label)
      if model.price != nil { Text(Copy.Purchase.once).tollType(.body, TollColor.label2) }
    }
    .accessibilityElement(children: .combine)
  }

  private var footnote: some View {
    Text(Copy.Purchase.footnote)
      .tollType(TollType(size: 12, lineHeight: 17, weight: .regular, style: .caption))
      .foregroundStyle(TollColor.label2)
      .multilineTextAlignment(.center)
      .frame(maxWidth: .infinity)
  }

  private func buy() async {
    working = true
    defer { working = false }
    if let page = PurchasePage(await model.buy()) { outcome = page }
  }

  private func restore() async {
    working = true
    defer { working = false }
    if let page = PurchasePage(await model.restore()) { outcome = page }
  }
}
