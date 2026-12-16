import SwiftUI
import TollCore
import TollUI

/// Where a purchase or a restore lands (`PurchasePage`, D122): on the purchase sheet in the offer's
/// place, from Tonight, Settings or Welcome's "Buy it now" (D133), for either way to pay (D163).
/// Each says what happened, with its button on the main button's line over a link or the link's
/// room (#135).
struct PurchasePageView: View {
  let page: PurchasePage
  /// The offer's height on the purchase sheet.
  let height: CGFloat
  /// Ask to Buy's line, which depends on where the free nights are.
  let pendingLine: String
  /// The free nights' segments after buying, all filled.
  let nights: Int
  let working: Bool
  /// Legacy Edition just bought with Monthly still renewing (D163): the bought page says so, with
  /// Manage subscription in the link's room.
  var monthlyStillOn = false
  let buy: () -> Void
  let restore: () -> Void
  var manage: () -> Void = {}
  /// Done, OK and Not now.
  let close: () -> Void
  /// "No purchase found"'s OK: the offer again; over Welcome, `close`.
  let back: () -> Void

  var body: some View {
    switch page {
    case .purchased:
      OutcomeSheet(
        symbol: .purchased, tint: TollColor.accent, title: Copy.Purchase.doneTitle,
        line: monthlyStillOn ? Copy.Purchase.monthlyStillOn : Copy.Purchase.doneLine,
        nights: nights, height: height, overhang: PurchaseSheet.linkOverhang
      ) {
        PrimaryButton(Copy.Purchase.done, action: close)
        if monthlyStillOn {
          QuietButton(Copy.Plans.manage, tone: .accent, type: .smallQuiet, action: manage)
            .frame(maxWidth: .infinity)
        } else {
          LinkRoom(type: .smallQuiet)
        }
      }
    case .pending:
      OutcomeSheet(
        symbol: .askToBuy, tint: TollColor.accent, title: Copy.Purchase.pendingTitle,
        line: pendingLine, height: height, overhang: PurchaseSheet.linkOverhang
      ) {
        PrimaryButton(Copy.Purchase.ok, action: close)
        LinkRoom(type: .smallQuiet)
      }
    case .failed:
      retry(
        symbol: .failed, tint: TollColor.warn, title: Copy.Purchase.failedTitle,
        line: Copy.Purchase.failedBody, again: buy)
    // Nothing went wrong on the person's side, so the tile is grey, as "No purchase found" is.
    case .unanswered:
      retry(
        symbol: .unanswered, tint: TollColor.label2, title: Copy.Purchase.unansweredTitle,
        line: Copy.Purchase.unansweredBody, again: buy)
    case .restoreUnanswered:
      retry(
        symbol: .unanswered, tint: TollColor.label2, title: Copy.Purchase.unansweredTitle,
        line: Copy.Purchase.restoreUnansweredBody, again: restore)
    // The person may have been charged, so the way on is to restore, which never charges.
    case .unconfirmed:
      OutcomeSheet(
        symbol: .unconfirmed, tint: TollColor.label2, title: Copy.Purchase.unconfirmedTitle,
        line: Copy.Purchase.unconfirmedBody, height: height, overhang: PurchaseSheet.linkOverhang
      ) {
        PrimaryButton(Copy.Purchase.restore, action: restore).disabled(working)
        QuietButton(Copy.Purchase.notNow, type: .smallQuiet, action: close)
          .frame(maxWidth: .infinity)
      }
    case .nothingToRestore:
      OutcomeSheet(
        symbol: .notFound, tint: TollColor.label2, title: Copy.Purchase.restoreNoneTitle,
        line: Copy.Purchase.restoreNoneBody, height: height, overhang: PurchaseSheet.linkOverhang
      ) {
        PrimaryButton(Copy.Purchase.ok, action: back)
        LinkRoom(type: .smallQuiet)
      }
    }
  }

  /// A purchase or restore that didn't finish: what happened, "Try again" on "Keep it"'s line, "Not
  /// now".
  private func retry(
    symbol: TollSymbol, tint: Color, title: String, line: String, again: @escaping () -> Void
  ) -> some View {
    OutcomeSheet(
      symbol: symbol, tint: tint, title: title, line: line, height: height,
      overhang: PurchaseSheet.linkOverhang
    ) {
      PrimaryButton(Copy.Purchase.tryAgain, action: again).disabled(working)
      QuietButton(Copy.Purchase.notNow, type: .smallQuiet, action: close)
        .frame(maxWidth: .infinity)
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
