import SwiftUI
import TollCore
import TollUI

/// Which block the pause is for (D136), with more than one on that allows pauses: a chip each, the
/// night first, the chosen one amber with a tick, never colour alone. A tap asks for that block,
/// as its Pause on Tonight would.
struct BlockChoice: View {
  let model: AppModel
  let choice: PauseChoice
  let chosen: PauseChoice.Option

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(Copy.Door.which)
        .tollType(.detail, TollColor.label2)
        .accessibilityAddTraits(.isHeader)
      ViewThatFits(in: .horizontal) {
        HStack(spacing: 8) { chips }
        VStack(alignment: .leading, spacing: 8) { chips }
      }
    }
    .tollHaptic(.selection, trigger: chosen.id)
  }

  @ViewBuilder private var chips: some View {
    ForEach(choice.options) { option in
      let picked = option.id == chosen.id
      let shape = RoundedRectangle(cornerRadius: TollRadius.chip, style: .continuous)
      let name = option.isNight ? Copy.Door.night : option.name
      Button {
        model.askDoor(option.id)
      } label: {
        HStack(spacing: 6) {
          Image(symbol: picked ? .done : .block(option.kind)).unredacted()
            .tollGlyph(13, weight: .semibold)
            .foregroundStyle(picked ? TollColor.accent : TollColor.label2)
            .accessibilityHidden(true)
          Text(name).tollType(.action, TollColor.label)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: TollSpacing.minTapTarget)
        .background(picked ? TollColor.accentSoft : TollColor.surfaceRaised, in: shape)
        .overlay(shape.strokeBorder(picked ? TollColor.accent : TollColor.separator))
        .contentShape(shape)
      }
      .buttonStyle(.plain)
      .fixedSize()
      .accessibilityLabel(Copy.Door.chipSpoken(name))
      .accessibilityValue(Copy.Door.pausesLeft(option.supply.left, of: option.supply.max))
      .accessibilityAddTraits(picked ? .isSelected : [])
    }
  }
}

/// No block that's on allows pauses (D136): it says so, and that the rest still works.
struct DoorNoPauses: View {
  let model: AppModel

  var body: some View {
    SheetPage(height: 360) {
      IconTile(.unlock, size: .sheet, accent: false)
      SheetTitle(Copy.Door.noPausesTitle).padding(.top, 18)
      SheetBody(Copy.Door.noPausesBody).padding(.top, 10)
      Text(Copy.Door.othersWork)
        .tollType(TollType(size: 14, lineHeight: 20, weight: .regular, style: .subheadline))
        .foregroundStyle(TollColor.label2)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 8)
    } actions: {
      PrimaryButton(Copy.Door.ok) { model.dismissDoor() }
    }
  }
}
