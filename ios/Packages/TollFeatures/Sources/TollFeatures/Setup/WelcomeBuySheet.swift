import SwiftUI
import TollCore
import TollUI

/// Welcome's "Buy it now" when it didn't go through (D133): the purchase sheet's own pages, at the
/// board's 374, over Welcome. Before this, setup moved on as if it had. Closing a page or the sheet
/// goes on to setup, as buying does; bought on Try again or found on Restore, it closes and
/// Welcome's card says Purchased.
struct WelcomeBuySheet: View {
  let model: SetupModel
  @State private var page: PurchasePage
  @State private var working = false
  @Environment(\.dismiss) private var dismiss
  /// The board's small sheet, as Settings' and Welcome's restore pages (#201).
  static let height: CGFloat = 374

  init(model: SetupModel, page: PurchasePage) {
    self.model = model
    _page = State(initialValue: page)
  }

  var body: some View {
    ZStack {
      Group {
        PurchasePageView(
          page: page, height: Self.height, pendingLine: pendingLine,
          nights: model.app.config.trial.nights, working: working,
          buy: { Task { await buy() } }, restore: { Task { await restore() } },
          close: { dismiss() }, back: { dismiss() }
        )
        .id(page)
      }
      .transition(Motion.pageSwap)
    }
    .animation(Motion.movement, value: page)
  }

  /// Before Done the free nights haven't started, so "continue" isn't true yet; with them used,
  /// Dusk turns on when someone approves.
  private var pendingLine: String {
    model.offer(now: Date()).isFree ? Copy.Purchase.pendingSetupBody : Copy.Purchase.pendingBody
  }

  private func buy() async {
    working = true
    defer { working = false }
    let outcome = await model.app.buy()
    if outcome == .purchased { return dismiss() }
    if let next = PurchasePage(outcome) { page = next }
  }

  private func restore() async {
    working = true
    defer { working = false }
    let outcome = await model.app.restore()
    if outcome == .restored { return dismiss() }
    if let next = PurchasePage(outcome) { page = next }
  }
}
