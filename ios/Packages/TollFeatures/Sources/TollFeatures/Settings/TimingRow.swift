import SwiftUI
import TollCore
import TollUI

/// Settings › Sleep's switch for personal timing (#171, D65), applied with the screen's Save.
/// The model learns only from Health's sleep, so without Health the row offers Health instead
/// of a switch that couldn't do anything, and with too little of it says so (D135).
struct TimingRow: View {
  let setting: TimingSetting
  @Binding var on: Bool
  let useHealth: () -> Void

  var body: some View {
    if setting.kind == .needsSleep {
      // Health is chosen but holds too little sleep: nothing to switch on yet, and nothing here
      // can add it (D135).
      CardRow(Copy.Timing.row, detail: setting.detail, size: .list) {
        IconTile(.timing, accent: false)
      }
      .accessibilityElement(children: .combine)
    } else if setting.kind == .needsHealth {
      // The link under the words, as a card's action, so neither the title nor the link is
      // squeezed into a column beside the other.
      HStack(alignment: .top, spacing: TollSpacing.rowGap) {
        IconTile(.timing, accent: false)
        VStack(alignment: .leading, spacing: 0) {
          RowText(title: Copy.Timing.row, detail: setting.detail)
          Button(action: useHealth) {
            // On the first line's baseline and flush left, so at accessibility sizes the link
            // wraps as text does, not centred round its glyph.
            HStack(alignment: .firstTextBaseline, spacing: 6) {
              Image(symbol: .health).unredacted()
                .tollGlyph(13, weight: .semibold)
                .accessibilityHidden(true)
              Text(Copy.Fit.useHealth).multilineTextAlignment(.leading)
            }
            .tollType(.link, TollColor.accent)
            .frame(minHeight: TollSpacing.minTapTarget)
            .contentShape(Rectangle())
          }
          .buttonStyle(.tollPressable)
        }
      }
      .padding(.top, 12)
    } else {
      // A card row, so at accessibility sizes the switch goes under the words, as weekends' does.
      // This week's start while it's on as saved; what it does once the switch has moved.
      CardRow(
        Copy.Timing.row, detail: on == (setting.kind == .on) ? setting.detail : setting.about,
        size: .list
      ) {
        IconTile(.timing, accent: false)
      } trailing: {
        Toggle(Copy.Timing.row, isOn: $on)
          .labelsHidden()
          .tint(TollColor.accentFill)
      }
    }
  }
}
