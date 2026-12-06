import SwiftUI
import TollCore
import TollData
import TollUI

/// The purchase (the canvas's Purchase sheet and its three outcomes): what the free nights did, what
/// buying keeps, the price once. Opens only from the last-day pill, Home's Paused card and Settings
/// (D33). Closing Apple's payment sheet changes nothing here.
struct PurchaseSheet: View {
  let model: AppModel
  let home: HomeSnapshot
  @Environment(\.dismiss) private var dismiss
  @State private var working = false
  @State private var outcome: Outcome?
  @Environment(\.dynamicTypeSize) private var typeSize
  /// The offer's height, kept by its outcomes: buying or restoring swaps the content in place and the
  /// sheet doesn't move.
  static let height: CGFloat = 674
  /// How far the link under the button reaches into the indicator's space (design §2.1). Every page
  /// has a link or its room, so every page's button sits on "Keep it"'s line (#135).
  static let linkOverhang: CGFloat = 14

  init(model: AppModel, home: HomeSnapshot, outcome: Outcome? = nil) {
    self.model = model
    self.home = home
    _outcome = State(initialValue: outcome)
  }

  enum Outcome {
    /// Bought or restored: something appears, instead of the sheet just closing (#77).
    case purchased
    case pending, failed, nothingToRestore
    /// The App Store gave no purchase to buy (`StoreProblem.unanswered`).
    case unanswered
    /// A restore the App Store didn't answer (`RestoreOutcome.unanswered`, #201).
    case restoreUnanswered
    /// A transaction that couldn't be verified (`StoreProblem.unconfirmed`, #202).
    case unconfirmed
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
    switch outcome {
    case nil: offer
    case .purchased:
      OutcomeSheet(
        symbol: .purchased, tint: TollColor.accent, title: Copy.Purchase.doneTitle,
        line: Copy.Purchase.doneLine, nights: model.config.trial.nights, height: Self.height,
        overhang: Self.linkOverhang
      ) {
        PrimaryButton(Copy.Purchase.done) { dismiss() }
        LinkRoom(type: .smallQuiet)
      }
    case .pending:
      OutcomeSheet(
        symbol: .askToBuy, tint: TollColor.accent, title: Copy.Purchase.pendingTitle,
        line: model.state.trial.entitled
          ? Copy.Purchase.pendingTrialBody : Copy.Purchase.pendingBody, height: Self.height,
        overhang: Self.linkOverhang
      ) {
        PrimaryButton(Copy.Purchase.ok) { dismiss() }
        LinkRoom(type: .smallQuiet)
      }
    case .failed:
      retry(
        symbol: .failed, tint: TollColor.warn, title: Copy.Purchase.failedTitle,
        line: Copy.Purchase.failedBody
      ) { await buy() }
    // Nothing went wrong on the person's side, so the tile is grey, as "No purchase found" is.
    case .unanswered:
      retry(
        symbol: .unanswered, tint: TollColor.label2, title: Copy.Purchase.unansweredTitle,
        line: Copy.Purchase.unansweredBody
      ) { await buy() }
    case .restoreUnanswered:
      retry(
        symbol: .unanswered, tint: TollColor.label2, title: Copy.Purchase.unansweredTitle,
        line: Copy.Purchase.restoreUnansweredBody
      ) { await restore() }
    // The person may have been charged, so the way on is to restore, which never charges.
    case .unconfirmed:
      OutcomeSheet(
        symbol: .unconfirmed, tint: TollColor.label2, title: Copy.Purchase.unconfirmedTitle,
        line: Copy.Purchase.unconfirmedBody, height: Self.height, overhang: Self.linkOverhang
      ) {
        PrimaryButton(Copy.Purchase.restore) { Task { await restore() } }.disabled(working)
        QuietButton(Copy.Purchase.notNow, type: .smallQuiet) { dismiss() }
          .frame(maxWidth: .infinity)
      }
    case .nothingToRestore:
      OutcomeSheet(
        symbol: .notFound, tint: TollColor.label2, title: Copy.Purchase.restoreNoneTitle,
        line: Copy.Purchase.restoreNoneBody, height: Self.height,
        overhang: Self.linkOverhang
      ) {
        PrimaryButton(Copy.Purchase.ok) { outcome = nil }
        LinkRoom(type: .smallQuiet)
      }
    }
  }

  /// A purchase or restore that didn't finish: what happened, "Try again" on "Keep it"'s line, "Not
  /// now".
  private func retry(
    symbol: TollSymbol, tint: Color, title: String, line: String,
    again: @escaping @MainActor () async -> Void
  ) -> some View {
    OutcomeSheet(
      symbol: symbol, tint: tint, title: title, line: line, height: Self.height,
      overhang: Self.linkOverhang
    ) {
      PrimaryButton(Copy.Purchase.tryAgain) { Task { await again() } }.disabled(working)
      QuietButton(Copy.Purchase.notNow, type: .smallQuiet) { dismiss() }
        .frame(maxWidth: .infinity)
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
    } actions: {
      if !typeSize.isAccessibilitySize { price.padding(.bottom, 14) }
      PrimaryButton(Copy.Purchase.keep) { Task { await buy() } }.disabled(working)
      QuietButton(Copy.Purchase.restore, type: .smallQuiet) { Task { await restore() } }
        .frame(maxWidth: .infinity)
        .disabled(working)
    }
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
    switch await model.buy() {
    case .purchased: outcome = .purchased
    case .cancelled: break
    case .pending: outcome = .pending
    case .problem(let problem):
      outcome = problem.unanswered ? .unanswered : problem.unconfirmed ? .unconfirmed : .failed
    }
  }

  private func restore() async {
    working = true
    defer { working = false }
    switch await model.restore() {
    case .restored: outcome = .purchased
    case .nothingFound: outcome = .nothingToRestore
    case .unanswered: outcome = .restoreUnanswered
    case .cancelled: break
    }
  }
}

/// Purchase · waiting for approval, failed, no answer, not confirmed, nothing to restore: a 48 pt
/// tile, a title, a sentence.
struct OutcomeSheet<Actions: View>: View {
  let symbol: TollSymbol
  let tint: Color
  let title: String
  var line: String?
  /// After buying: the free nights' segments, all filled.
  var nights: Int?
  /// The board's 374 on its own; the offer's height when it replaces the offer.
  var height: CGFloat = 374
  var overhang: CGFloat = 0
  @ViewBuilder let actions: Actions

  var body: some View {
    SheetPage(height: height, overhang: overhang) {
      Image(symbol: symbol).unredacted()
        .font(.system(size: TileSize.sheet.symbol, weight: .medium))
        .foregroundStyle(tint)
        .frame(width: TileSize.sheet.side, height: TileSize.sheet.side)
        .background(
          TollColor.surfaceRaised,
          in: RoundedRectangle(cornerRadius: TileSize.sheet.radius, style: .continuous)
        )
        .accessibilityHidden(true)
      SheetTitle(title).padding(.top, 18)
      if let line { SheetBody(line) }
      if let nights {
        FreeNights(used: nights, total: nights, spoken: title).padding(.top, 14)
      }
    } actions: {
      actions
    }
  }
}
