import SwiftUI
import TollCore
import TollUI

/// The purchase sheet's lead once the free nights are over (D129): the person's own free nights as
/// their sky, a star for each night that was blocked, with the count under it and the reaches as
/// one quiet line. It takes the place of the segments and the two counts, so the sheet
/// keeps its height. A picture of what they did, with nothing said about losing it.
struct PurchaseLead: View {
  let week: PurchaseWeek

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      SkyScene(
        drawing: week.sky.drawing, light: week.sky.light, moon: week.sky.moon,
        moonInset: CGSize(width: 30, height: 28), moonRadius: 9,
        field: EdgeInsets(top: 16, leading: 20, bottom: 36, trailing: 20), horizon: 28,
        names: false
      )
      .frame(height: 140)
      .clipShape(RoundedRectangle(cornerRadius: TollRadius.card, style: .continuous))
      // Under the sky, not on it: over the picture the words had the sky behind them in light
      // and outgrew the land at larger sizes.
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Image(symbol: .sleep).unredacted()
          .tollGlyph(15, weight: .medium)
          .foregroundStyle(TollColor.accent)
        Text(week.number)
          .tollType(.rowTitle, TollColor.label)
          .fixedSize(horizontal: false, vertical: true)
      }
      .padding(.top, 12)
      if let reaches = week.reaches {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
          Image(symbol: .reach).unredacted()
            .tollGlyph(13, weight: .medium)
            .foregroundStyle(TollColor.label2)
          Text(reaches)
            .tollType(.detail, TollColor.label2)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 4)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(week.spoken)
  }
}
