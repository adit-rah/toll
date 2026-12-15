import SwiftUI
import TollCore
import TollUI

/// The choice's two options (D163): each a card with its name, what it keeps and StoreKit's
/// price, chosen with a tick in a ring and an amber edge, never colour alone. Monthly while it's
/// the person's says so and can't be chosen.
struct PlanOptions: View {
  let choice: PurchaseChoice
  let choose: (StoreProduct) -> Void

  var body: some View {
    VStack(spacing: 10) {
      ForEach(choice.options) { option in
        PlanOptionRow(option: option, chosen: option.product == choice.selected) {
          choose(option.product)
        }
      }
    }
  }
}

private struct PlanOptionRow: View {
  let option: PurchaseChoice.Option
  let chosen: Bool
  let choose: () -> Void
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    Button(action: choose) {
      HStack(alignment: .top, spacing: 12) {
        Image(symbol: mark).unredacted()
          .tollGlyph(20, weight: .medium)
          .foregroundStyle(chosen ? TollColor.accent : TollColor.label3)
          .frame(width: 24)
          .accessibilityHidden(true)
        // At accessibility sizes the price goes under the name, so neither squeezes.
        let layout =
          typeSize.isAccessibilitySize
          ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
          : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        layout {
          VStack(alignment: .leading, spacing: 1) {
            Text(option.title).tollType(.rowTitle, TollColor.label)
            Text(option.current ? Copy.Purchase.current : option.detail)
              .tollType(.detail, TollColor.label2)
          }
          .fixedSize(horizontal: false, vertical: true)
          if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
          Text(option.price)
            .tollType(
              TollType(size: 17, lineHeight: 22, weight: .semibold, style: .body, tabular: true),
              TollColor.label
            )
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .padding(.vertical, 14)
      .padding(.horizontal, TollSpacing.cardPadding)
      .frame(maxWidth: .infinity, minHeight: TollSpacing.minTapTarget, alignment: .leading)
      .background(
        TollColor.surfaceRaised,
        in: RoundedRectangle(cornerRadius: TollRadius.card, style: .continuous)
      )
      .overlay(
        RoundedRectangle(cornerRadius: TollRadius.card, style: .continuous)
          .strokeBorder(chosen ? TollColor.accent : TollColor.separator, lineWidth: chosen ? 2 : 1)
      )
      .contentShape(RoundedRectangle(cornerRadius: TollRadius.card, style: .continuous))
    }
    .buttonStyle(.tollPressable)
    .disabled(option.current)
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(chosen ? [.isSelected] : [])
  }

  private var mark: TollSymbol {
    if option.current { return .monthly }
    return chosen ? .chosen : .notChosen
  }
}
