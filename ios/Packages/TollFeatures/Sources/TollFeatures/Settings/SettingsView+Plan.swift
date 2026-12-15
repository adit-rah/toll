import SwiftUI
import TollCore
import TollUI

/// Settings' rows about paying (D163, `PlanSnapshot`): what the person has, a subscriber's way to
/// Legacy Edition, Manage subscription, and Restore. Built inline in the App card, so the card draws
/// a hairline only between rows that are there.
extension SettingsView {
  @ViewBuilder func planRows(_ plan: PlanSnapshot) -> some View {
    switch plan.have {
    case .freeNights:
      // The free nights as their segments, as on Tonight's pill (#168): all used once they end.
      let nights = model.config.trial.nights
      let night = model.trialNight(now: model.now)
      FreeNightsRow(
        detail: night.map { Copy.Settings.night($0, of: nights) },
        used: night.map { $0 - 1 } ?? (model.state.trial.entitled ? 0 : nights), total: nights,
        tonight: night.map { $0 - 1 }
      ) { if plan.offers { keepIt } }
    case .legacy, .monthly:
      SettingsRow(
        plan.title ?? "", detail: plan.detail, symbol: plan.have == .legacy ? .purchased : .monthly
      ) { if plan.offers { keepIt } }
    }
    // A subscriber's way to Legacy Edition: the choice, which warns that Monthly stays on.
    if let price = plan.legacy {
      Button(action: openPurchase) {
        SettingsRow(Copy.Plans.legacy, detail: price, glyph: true, symbol: .purchased) { Chevron() }
      }
      .buttonStyle(.plain)
    }
    // Apple's own sheet, inside Dusk: an action, no chevron and no glyph for leaving.
    if plan.manage {
      Button {
        Task { await model.manageSubscriptions() }
      } label: {
        SettingsRow(Copy.Plans.manage, detail: plan.manageDetail, symbol: .subscription)
      }
      .buttonStyle(.plain)
    }
  }

  /// The way to the choice, by day only: the count stays at night (D133).
  private var keepIt: some View {
    Button(action: openPurchase) {
      Text(Copy.Settings.keepIt)
        .frame(minHeight: TollSpacing.minTapTarget)
        .contentShape(Rectangle())
    }
    .tollType(.link, TollColor.accent)
  }

  /// An action, not a place: no chevron. Gone once Legacy Edition is found, except to say it
  /// worked; a subscriber may still have it on another Apple Account.
  @ViewBuilder var restoreRow: some View {
    if model.plan(now: model.now).restore || restored != nil {
      Button {
        Task { await restore() }
      } label: {
        SettingsRow(
          Copy.Settings.restore, detail: restored.map(Copy.Plans.restored),
          symbol: restored != nil ? .purchased : .restore)
      }
      .buttonStyle(.plain)
      .disabled(restoring || restored != nil)
    }
  }

  func restore() async {
    restoring = true
    defer { restoring = false }
    switch await model.restore() {
    case .restored: restored = model.state.trial.purchased ? .legacy : .monthly
    case .cancelled: break
    case let answer: restoreAnswer = answer
    }
  }
}
