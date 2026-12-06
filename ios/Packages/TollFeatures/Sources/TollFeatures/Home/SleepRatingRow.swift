import SwiftUI
import TollCore
import TollUI

/// "How did you sleep?" on last night's card (D65, D128): one optional answer in one tap. Five
/// bars that rise from "Badly" to "Very well"; the answer fills the bars up to it and names itself
/// beside the question, so it reads without colour. Tapping another bar changes it. Nothing asks
/// again, reminds, or marks a night without an answer.
struct SleepRatingRow: View {
  let night: Date
  let rating: Morning.Rating
  @Environment(\.rateNight) private var rateNight
  /// The tap shows at once; the record's answer replaces it when the night log is read again.
  @State private var tapped: Int?

  private var chosen: Int? { tapped ?? rating.chosen }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      AdaptiveStack(spacing: 8) {
        Text(Copy.Rating.question)
          .tollType(.rowTitle, TollColor.label)
          .fixedSize(horizontal: false, vertical: true)
          .accessibilityAddTraits(.isHeader)
        Spacer(minLength: 0)
        if let chosen {
          Text(Copy.Rating.name(chosen, of: rating.levels))
            .tollType(.rowTitle, TollColor.accent)
            .accessibilityHidden(true)
        }
      }
      HStack(alignment: .bottom, spacing: 8) {
        ForEach(1...rating.levels, id: \.self) { level in
          bar(level)
        }
      }
      HStack {
        Text(Copy.Rating.low)
        Spacer(minLength: 8)
        Text(Copy.Rating.high)
      }
      .tollType(.detail, TollColor.label2)
      .accessibilityHidden(true)
    }
    .tollHaptic(.selection, trigger: chosen)
  }

  /// One level: a bar as tall as its place on the scale, solid up to the answer and outlined past
  /// it, in a target at least 44 pt tall.
  private func bar(_ level: Int) -> some View {
    let filled = chosen.map { level <= $0 } ?? false
    let shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
    // From 10 to 40 pt: steep enough to read as a scale that rises, not as five fields.
    let height = 4 + CGFloat(level) * 36 / CGFloat(rating.levels)
    return Button {
      tapped = level
      rateNight?(night, level)
    } label: {
      shape
        .fill(filled ? TollColor.accent : Color.clear)
        .overlay {
          shape.strokeBorder(filled ? TollColor.accent : TollColor.label2, lineWidth: 1)
        }
        .frame(height: height)
        .frame(maxWidth: .infinity, minHeight: TollSpacing.minTapTarget, alignment: .bottom)
        .contentShape(Rectangle())
    }
    .buttonStyle(.tollPressable)
    .accessibilityLabel(Copy.Rating.spoken(level, of: rating.levels))
    .accessibilityHint(Copy.Rating.hint)
    .accessibilityAddTraits(chosen == level ? .isSelected : [])
  }
}
