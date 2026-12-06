import SwiftUI
import TollCore
import TollUI

/// The purchase sheet's lead once the free nights are over (D129): the person's own free nights as
/// their sky, a star for each night that was blocked, with the count on the land under it and the
/// reaches as one quiet line. It takes the place of the segments and the two counts, so the sheet
/// keeps its height. A picture of what they did, with nothing said about losing it.
struct PurchaseLead: View {
  let week: PurchaseWeek

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      SkyScene(
        drawing: week.sky.drawing, light: week.sky.light, moon: week.sky.moon,
        moonInset: CGSize(width: 30, height: 28), moonRadius: 9,
        field: EdgeInsets(top: 16, leading: 20, bottom: 52, trailing: 20), horizon: 44,
        names: false
      )
      .frame(height: 168)
      .overlay(alignment: .bottomLeading) {
        HStack(spacing: 8) {
          Image(symbol: .sleep).unredacted()
            .tollGlyph(15, weight: .medium)
            .foregroundStyle(TollColor.accent)
          Text(week.number).tollType(.rowTitle, TollColor.label)
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 10)
      }
      .clipShape(RoundedRectangle(cornerRadius: TollRadius.card, style: .continuous))
      if let reaches = week.reaches {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
          Image(symbol: .reach).unredacted()
            .tollGlyph(13, weight: .medium)
            .foregroundStyle(TollColor.label2)
          Text(reaches)
            .tollType(.detail, TollColor.label2)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 10)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(week.spoken)
  }
}
