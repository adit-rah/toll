import SwiftUI
import TollCore
import TollUI

/// Last night against the person's usual (D130), on its card: which way it went as the trends'
/// glyph, so it reads without colour, the verdict, and what made it so in one quiet line.
struct NightReadLine: View {
  let read: NightRead

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      TrendGlyph(way: read.way)
      VStack(alignment: .leading, spacing: 2) {
        Text(read.title)
          .tollType(.rowTitle, TollColor.label)
          .fixedSize(horizontal: false, vertical: true)
        Text(read.detail)
          .tollType(.detail, TollColor.label2)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(read.spoken)
  }
}
