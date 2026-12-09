import SwiftUI
import TollCore
import TollUI

/// The block's own pauses (D136), under its details: how many a week, None among them, and for a
/// block other than the night the wait first and how long a pause opens it. The night's wait and
/// length stay as they are, so it shows only the count. Saved with the rest; while the block is on
/// the change waits for its end, as every edit does (B-3).
struct PausesCard: View {
  @Bindable var model: BlockEditorModel

  var body: some View {
    let config = model.app.config
    let pauses = model.block.pauses
    VStack(alignment: .leading, spacing: 0) {
      SectionHeader(Copy.Blocks.pauses).padding(.horizontal, 4)
      Card {
        ChoiceRow(
          title: Copy.Blocks.pausesAWeek, values: Array(config.unlocks.weekly),
          value: pauses.weekly, words: Copy.Blocks.pausesCount
        ) { model.block.pauses.weekly = $0 }
        if !model.isSleep && pauses.allowed {
          Hairline()
          ChoiceRow(
            title: Copy.Blocks.pauseWait, values: config.door.waitChoices,
            value: pauses.waitSeconds, words: Copy.Blocks.seconds
          ) { model.block.pauses.waitSeconds = $0 }
          Hairline()
          ChoiceRow(
            title: Copy.Blocks.pauseLength, values: config.door.minuteChoices,
            value: pauses.minutes, words: Copy.Blocks.minutes,
            spoken: Copy.Blocks.minutesSpoken
          ) { model.block.pauses.minutes = $0 }
        }
      }
      .padding(.top, 8)
      Footnote(Copy.Blocks.pausesNote(pauses.weekly, config: config))
        .padding(.top, TollSpacing.underCard)
    }
  }
}

/// One of a few values with Apple's stepper, its words and value read out together. A value not
/// among them (a block saved before) steps to its nearest.
private struct ChoiceRow: View {
  let title: String
  let values: [Int]
  let value: Int
  let words: (Int) -> String
  var spoken: ((Int) -> String)?
  let set: (Int) -> Void

  var body: some View {
    let index = values.firstIndex(of: value) ?? nearest
    // At either end the stepper's button is off, as Apple's is at its range's ends.
    Stepper(
      onIncrement: index + 1 < values.count ? { set(values[index + 1]) } : nil,
      onDecrement: index > 0 ? { set(values[index - 1]) } : nil
    ) {
      AdaptiveStack(spacing: 4) {
        Text(title).tollType(.rowTitle, TollColor.label)
        Spacer(minLength: 0)
        Text(words(value))
          .tollType(.rowTitle, TollColor.label2)
          .monospacedDigit()
      }
    }
    .padding(.vertical, 8)
    .frame(minHeight: 54)
    .accessibilityValue((spoken ?? words)(value))
    .tollHaptic(.selection, trigger: value)
  }

  private var nearest: Int {
    values.indices.min { abs(values[$0] - value) < abs(values[$1] - value) } ?? 0
  }
}
