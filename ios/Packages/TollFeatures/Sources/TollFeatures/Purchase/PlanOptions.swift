import SwiftUI
import TollCore
import TollUI

/// The choice's two options (D163): each a card with its name, what it keeps and StoreKit's
/// price, chosen with a tick in a ring and an amber edge, never colour alone. Monthly while it's
/// the person's says so and can't be chosen.
struct PlanOptions: View {
  let choice: PurchaseChoice
  /// Monthly's own option while it's the person's; left out where the sheet has no room, since
  /// the warning under the choice says it keeps renewing.
  var current = true
  let choose: (StoreProduct) -> Void

  var body: some View {
    VStack(spacing: 10) {
      ForEach(choice.options.filter { current || !$0.current }) { option in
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
  @Environment(\.night) private var isNight
  @Environment(\.colorSchemeContrast) private var contrast

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: TollRadius.card, style: .continuous)
    Button(action: choose) {
      HStack(alignment: .top, spacing: 12) {
        Image(symbol: mark).unredacted()
          .tollGlyph(20, weight: .medium)
          .foregroundStyle(chosen ? TollColor.accent : TollColor.label3)
          .frame(minWidth: 24)
          .accessibilityHidden(true)
        // At accessibility sizes the price goes under the name, so neither squeezes.
        let layout =
          typeSize.isAccessibilitySize
          ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
          : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        layout {
          VStack(alignment: .leading, spacing: 1) {
            Text(option.title).tollType(.rowTitle, TollColor.label)
            Text(option.current ? Copy.Purchase.current : option.detail)
              .tollType(.detail, TollColor.label2)
          }
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: .infinity, alignment: .leading)
          price
        }
      }
      .padding(.vertical, 14)
      .padding(.horizontal, TollSpacing.cardPadding)
      .frame(maxWidth: .infinity, minHeight: TollSpacing.minTapTarget, alignment: .leading)
      .background {
        shape.fill(TollColor.surfaceRaised)
        if chosen && contrast != .increased {
          shape.fill(
            RadialGradient(
              colors: [TollColor.accent.opacity(isNight ? 0.04 : 0.09), .clear],
              center: .topLeading, startRadius: 0, endRadius: 220))
        }
      }
      .overlay(
        shape.strokeBorder(
          chosen ? TollColor.accent : TollColor.separator, lineWidth: chosen ? 2 : 1)
      )
      .contentShape(shape)
      .animation(Motion.tactile, value: chosen)
    }
    .buttonStyle(.tollPressable)
    .disabled(option.current)
    .tollHaptic(.selection, trigger: chosen)
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(chosen ? [.isSelected] : [])
  }

  /// StoreKit's price over what it's for ("once", "a month"), by the name's first line; before
  /// StoreKit answers, only what it's for.
  private var price: some View {
    VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 1) {
      if let amount = option.amount {
        Text(amount)
          .tollType(
            TollType(size: 17, lineHeight: 21, weight: .semibold, style: .body, tabular: true),
            TollColor.label)
      }
      Text(option.unit).tollType(.detail, TollColor.label2)
    }
    .fixedSize()
  }

  private var mark: TollSymbol {
    if option.current { return .monthly }
    return chosen ? .chosen : .notChosen
  }
}
