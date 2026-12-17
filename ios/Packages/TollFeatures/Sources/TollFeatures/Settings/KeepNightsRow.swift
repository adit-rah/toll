import SwiftUI
import TollCore
import TollUI

/// Settings' switch for Dusk's copy of the nights in the Keychain (D147): on by default, and the
/// detail says where it is, or that the nights are only on this phone. Hidden until the Keychain
/// answers, so it never shows a choice it hasn't read.
struct KeepNightsRow: View {
  let model: AppModel

  var body: some View {
    if let keeping = model.keepsNights {
      Toggle(isOn: Binding(get: { keeping }, set: { model.keepNights($0) })) {
        HStack(spacing: TollSpacing.rowGap) {
          IconTile(.keptNights, accent: false)
          RowText(
            title: Copy.Settings.keepNights,
            detail: keeping ? Copy.Settings.keepNightsOn : Copy.Settings.keepNightsOff)
        }
      }
      .tint(TollColor.accentFill)
      .padding(.vertical, 8)
      .frame(minHeight: 60)
    }
  }
}
