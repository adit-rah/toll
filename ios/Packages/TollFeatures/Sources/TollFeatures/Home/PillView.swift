import SwiftUI
import TollCore
import TollUI

/// The pill in the bar (under it at accessibility sizes). A free night is grey on `surface`, the last one amber on its tint (D33).
/// It shows every free night (D137). While the price may show it opens the purchase sheet (D75),
/// so it carries a chevron, dims while pressed and says what a tap does; while anything is locked
/// it's the same shape as a plain label, with no chevron, since nothing is sold then.
struct PillView: View {
  let pill: HomeSnapshot.Pill
  /// Off only where the bar is too narrow for both: the words still say which night.
  var segments = true
  let open: () -> Void
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    Group {
      if pill.opens {
        Button(action: open) { shape(chevron: true) }
          .buttonStyle(.tollPressable)
          .accessibilityHint(Copy.Home.pillHint)
      } else {
        shape(chevron: false)
          .accessibilityElement(children: .combine)
      }
    }
    .accessibilityIdentifier("tonight.pill")
    .padding(.vertical, -7)
  }

  private func shape(chevron: Bool) -> some View {
    let last = pill.kind == .lastNight
    // At accessibility sizes the segments go over the words, so the words have the whole width
    // and don't break mid-phrase beside them (D139).
    let layout =
      typeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 6))
    return layout {
      // The free nights as segments, the ones already ended filled and tonight's ringed (#77,
      // the audit): night 2 and night 9 look different without the words.
      if segments {
        FreeNights(
          used: pill.night - 1, total: pill.nights, tonight: pill.night - 1, spoken: pill.text
        )
        .accessibilityHidden(true)
      }
      HStack(spacing: 6) {
        Text(pill.text).fixedSize(horizontal: false, vertical: true)
        if chevron {
          Image(symbol: .forward).unredacted().tollGlyph(10, weight: .bold)
            .accessibilityHidden(true)
        }
      }
    }
    .tollType(
      last ? .trailing : TollType(size: 13, lineHeight: 18, weight: .medium, style: .footnote),
      last ? TollColor.accent : TollColor.label2
    )
    .padding(.leading, 14)
    .padding(.trailing, chevron ? 12 : 14)
    .padding(.vertical, typeSize.isAccessibilitySize ? 8 : 0)
    .frame(minHeight: 30)
    .tollSurface(
      RoundedRectangle(cornerRadius: TollRadius.tag, style: .continuous),
      fill: last ? TollColor.accentSoft : TollColor.surface,
      elevation: .control
    )
    .frame(minHeight: TollSpacing.minTapTarget)
    .contentShape(Rectangle())
  }
}

/// The free nights as segments, a week to a row (D59, D78): one row of seven reads as a week
/// without words, and more nights would wrap a week to a row.
struct FreeNights: View {
  let used: Int
  let total: Int
  var tonight: Int?
  let spoken: String

  var body: some View {
    Pips(
      filled: used, total: total, style: .segments, spoken: spoken, perRow: 7, current: tonight)
  }
}
