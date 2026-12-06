import SwiftUI
import TollCore
import TollUI

/// Settings' and Welcome's "Restore purchase" when it found none: "No purchase found" with OK, or
/// the purchase sheet's "The App Store didn't answer" with Try again (#201). Its pages swap in
/// place, as the purchase sheet's do, and each keeps the link's room, so OK sits where Try again
/// was (#135).
struct RestoreSheet: View {
  let restore: @MainActor () async -> RestoreOutcome
  /// Found on Try again: whoever opened the sheet says so as it closes.
  let restored: @MainActor () -> Void
  @State private var outcome: RestoreOutcome
  @State private var working = false
  @Environment(\.dismiss) private var dismiss

  init(
    outcome: RestoreOutcome, restore: @escaping @MainActor () async -> RestoreOutcome,
    restored: @escaping @MainActor () -> Void = {}
  ) {
    _outcome = State(initialValue: outcome)
    self.restore = restore
    self.restored = restored
  }

  var body: some View {
    ZStack {
      Group { page }.transition(Motion.pageSwap)
    }
    .animation(Motion.movement, value: outcome)
  }

  @ViewBuilder private var page: some View {
    if outcome == .unanswered {
      OutcomeSheet(
        symbol: .unanswered, tint: TollColor.label2, title: Copy.Purchase.unansweredTitle,
        line: Copy.Purchase.restoreUnansweredBody, overhang: PurchaseSheet.linkOverhang
      ) {
        PrimaryButton(Copy.Purchase.tryAgain) { Task { await again() } }.disabled(working)
        QuietButton(Copy.Purchase.notNow, type: .smallQuiet) { dismiss() }
          .frame(maxWidth: .infinity)
      }
    } else {
      OutcomeSheet(
        symbol: .notFound, tint: TollColor.label2, title: Copy.Purchase.restoreNoneTitle,
        line: Copy.Purchase.restoreNoneBody, overhang: PurchaseSheet.linkOverhang
      ) {
        PrimaryButton(Copy.Purchase.ok) { dismiss() }
        LinkRoom(type: .smallQuiet)
      }
    }
  }

  private func again() async {
    working = true
    defer { working = false }
    let next = await restore()
    switch next {
    case .restored:
      restored()
      dismiss()
    case .cancelled: break
    case .nothingFound, .unanswered: outcome = next
    }
  }
}
