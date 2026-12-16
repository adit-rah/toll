import SwiftUI
import TollCore
import TollUI

/// The deal (D165), after Dusk: that Dusk is paid, the free nights and what happens when they end
/// (or when they ended), the two options at StoreKit's prices in the choice's order with its
/// default (`PurchaseChoice`), the subscription's terms and links as the purchase sheet shows them
/// (3.1.2), then the main button, the option chosen's own button ("Subscribe" or "Buy Legacy
/// Edition", as the sheet's), and Restore. At the default sizes
/// the terms sit pinned over the buttons, so they're whole without scrolling on the smallest
/// phone; at accessibility sizes they scroll with the options, and only the main button stays
/// pinned (design §2.1). Choosing an option changes nothing else, with no motion (D163).
struct DealView: View {
  let model: SetupModel
  let deal: SetupEntry.Deal
  @State private var selected: StoreProduct?
  /// A restore that found nothing, or got no answer (#201).
  @State private var restoreAnswer: RestoreOutcome?
  @Environment(\.dynamicTypeSize) private var typeSize

  private var app: AppModel { model.app }
  private var nights: Int { app.config.trial.nights }

  var body: some View {
    let choice = PurchaseChoice(trial: app.state.trial, prices: app.prices, selected: selected)
    let large = typeSize.isAccessibilitySize
    SetupPage(title: Copy.Deal.title, subtitle: freeLine, endsWithLink: !large) {
      VStack(alignment: .leading, spacing: 0) {
        // The free nights as a shape before the first one: a week of them, none used (#77). The
        // line above says it, so VoiceOver reads it once.
        if deal == .fresh {
          FreeNights(used: 0, total: nights, spoken: freeLine)
            .accessibilityHidden(true)
            .padding(.top, 12)
        }
        SetupLine(endLine).padding(.top, 12)
        PlanOptions(choice: choice) { selected = $0 }.padding(.top, 24)
        if choice.warns {
          MonthlyStaysOnNote { Task { await app.manageSubscriptions() } }.padding(.top, 12)
        }
        if large {
          PurchaseTerms(prices: app.prices).padding(.top, 22)
          VStack(spacing: 0) { links(choice) }.padding(.top, 8)
        }
      }
    } actions: {
      if !large { PurchaseTerms(prices: app.prices).padding(.bottom, 12) }
      PrimaryButton(main) { model.startSetup() }.disabled(model.working)
      if !large { HStack(spacing: 0) { links(choice) } }
    }
    // Paid while the deal shows (bought, restored, or StoreKit answering late): setup goes on. With
    // a sheet up, its closing does it.
    .onChange(of: paid) { _, paid in
      if paid, model.buyPage == nil, restoreAnswer == nil { model.goOnPaid() }
    }
    .sheet(
      isPresented: Binding(get: { model.buyPage != nil }, set: { if !$0 { model.buyPage = nil } }),
      onDismiss: { model.pageClosed() }
    ) {
      PurchaseSheet(
        model: app, home: nil, overDeal: deal, outcome: model.buyPage,
        selected: model.buyProduct)
    }
    .sheet(
      isPresented: Binding(get: { restoreAnswer != nil }, set: { if !$0 { restoreAnswer = nil } }),
      onDismiss: { if paid { model.goOnPaid() } }
    ) {
      if let restoreAnswer {
        RestoreSheet(outcome: restoreAnswer, restore: { await app.restore() })
      }
    }
  }

  private var paid: Bool { app.state.trial.paid(at: app.now, config: app.config) }

  private var freeLine: String {
    switch deal {
    case .fresh: Copy.Deal.free(nights: nights)
    case .used: Copy.Deal.used
    }
  }

  private var endLine: String { deal == .fresh ? Copy.Deal.whenTheyEnd : Copy.Deal.usedLine }

  private var main: String { deal == .fresh ? Copy.Fit.start(nights: nights) : Copy.Setup.setUp }

  /// The chosen option's button and Restore, side by side under the main button; at accessibility sizes, one under
  /// the other at the end of what scrolls.
  @ViewBuilder private func links(_ choice: PurchaseChoice) -> some View {
    QuietButton(Copy.Purchase.buy(choice.selected), tone: .accent, type: .smallQuiet) {
      Task { await model.buy(choice.selected) }
    }
    .frame(maxWidth: .infinity)
    .disabled(model.working)
    QuietButton(Copy.Purchase.restore, type: .smallQuiet) {
      Task { restoreAnswer = await model.restore() }
    }
    .frame(maxWidth: .infinity)
    .disabled(model.working)
  }
}
