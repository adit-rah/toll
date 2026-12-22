import SwiftUI
import TollCore
import TollUI

/// This week as seven dots; on a new week, last week in one line above seven empty ones (#103).
struct WeekDotsCard: View {
  let sleep: YourSleep

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      if let lastWeek = sleep.lastWeek {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
          Image(symbol: .sleep).unredacted()
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(TollColor.label2)
            .accessibilityHidden(true)
          Text(lastWeek)
            .tollType(.rowTitle, TollColor.label)
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
      }
      NightDots(bars: sleep.dots, key: true)
    }
    .padding(.vertical, TollSpacing.statsCardVertical)
    .padding(.horizontal, TollSpacing.cardPadding)
    .frame(maxWidth: .infinity, alignment: .leading)
    .tollSurface()
  }
}

/// How many of the nights apps were due to lock did, on time, and what the count leaves out (#313).
struct LockRecordCard: View {
  let record: LockRecord
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    let head =
      typeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
      : AnyLayout(HStackLayout(alignment: .top, spacing: 14))
    head {
      IconTile(.blocked, size: .row)
      VStack(alignment: .leading, spacing: 1) {
        Text(Copy.LockRecord.title).tollType(.rowTitle, TollColor.label)
        Text(record.value).tollType(.stat, TollColor.label)
        Text(record.detail).tollType(.detail, TollColor.label2)
        if !record.lines.isEmpty {
          // At the largest sizes each line wraps, and the space is what tells one from the next.
          VStack(alignment: .leading, spacing: typeSize.isAccessibilitySize ? 14 : 2) {
            ForEach(record.lines, id: \.self) { Text($0).tollType(.body, TollColor.label) }
          }
          .padding(.top, 8)
        }
      }
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(.vertical, TollSpacing.statsCardVertical)
    .padding(.horizontal, TollSpacing.cardPadding)
    .tollSurface()
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(record.spoken)
  }
}

/// A personal best, only when it's true and better than the person's own past (D65): a fact and
/// what it's measured against, never praise.
struct BestCard: View {
  let best: YourSleep.Best

  var body: some View {
    HStack(spacing: 14) {
      IconTile(.best, size: .large)
      RowText(title: best.title, detail: best.detail)
      Spacer(minLength: 0)
    }
    .padding(TollSpacing.cardPadding)
    .tollSurface()
    .accessibilityElement(children: .combine)
  }
}
