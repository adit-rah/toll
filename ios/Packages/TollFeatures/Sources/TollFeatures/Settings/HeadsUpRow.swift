import SwiftUI
import TollCore
import TollUI

/// Settings' heads-up switch (D68, #104). Turning it on asks iOS the first time. Once iOS has said
/// no, only iOS Settings can change that, so the row says so and leaves for it, like Screen Time's.
struct HeadsUpRow: View {
  let model: AppModel

  var body: some View {
    if model.notifications == .denied {
      Button(action: openSystemSettings) {
        SettingsRow(Copy.HeadsUp.row, detail: Copy.HeadsUp.rowDenied, symbol: .headsUp) {
          HStack(spacing: 6) {
            Text(Copy.HeadsUp.openSettings)
            Image(symbol: .openSettings).unredacted()
              .font(.system(size: 13, weight: .semibold))
              .accessibilityHidden(true)
          }
          .tollType(.link, TollColor.accent)
        }
      }
      .buttonStyle(.plain)
    } else {
      Toggle(isOn: on) {
        HStack(spacing: TollSpacing.rowGap) {
          IconTile(.headsUp, accent: false)
          RowText(
            title: Copy.HeadsUp.row,
            detail: Copy.HeadsUp.rowDetail(minutes: model.config.headsUp.leadMinutes))
        }
      }
      .tint(TollColor.accentFill)
      .padding(.vertical, 8)
      .frame(minHeight: 60)
    }
  }

  /// On only when it can arrive: chosen, here or on Tonight's offer, and allowed by iOS (D132).
  private var on: Binding<Bool> {
    Binding(
      get: { model.state.headsUp == true && model.notifications == .allowed },
      set: { on in
        if on {
          Task { await model.turnOnHeadsUp() }
        } else {
          model.turnOffHeadsUp()
        }
      })
  }
}
