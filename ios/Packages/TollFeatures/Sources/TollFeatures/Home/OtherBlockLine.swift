import SwiftUI
import TollCore
import TollUI

/// Tonight's one line about another block, only while one is on (D68, #89): a lock and the block's
/// kind before "Study on until 5:00 pm", in grey under the night's state, then that block's own
/// pauses as dots and its own quiet "Pause" quiet button (D136). While its pause is open the pause glyph
/// leads, "Study paused until 11:10 am", and "Lock again" takes Pause's place. At 0 left the
/// quiet button is absent, not dimmed.
struct OtherBlockLine: View {
  let line: HomeSnapshot.OtherBlock
  let openDoor: () -> Void
  let lockAgain: () -> Void

  var body: some View {
    // One line where it fits; the words, then the dots and the quiet button, where it doesn't.
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 12) {
        words
        if hasTrailing { trailing }
      }
      .fixedSize(horizontal: true, vertical: false)
      VStack(spacing: 10) {
        words
        if hasTrailing { trailing }
      }
    }
    .frame(maxWidth: .infinity)
  }

  private var words: some View {
    HStack(spacing: 6) {
      Image(symbol: line.paused ? .unlock : .blocked).unredacted()
        .foregroundStyle(line.paused ? TollColor.label2 : TollColor.accent)
        .accessibilityHidden(true)
      Image(symbol: .block(line.kind)).unredacted()
        .accessibilityHidden(true)
      Text(line.text).tollType(.heroLine, TollColor.label2)
        .fixedSize(horizontal: false, vertical: true)
    }
    .tollGlyph(13, weight: .semibold)
    .foregroundStyle(TollColor.label2)
    .multilineTextAlignment(.center)
    .accessibilityElement(children: .combine)
  }

  private var hasTrailing: Bool { line.supply != nil || line.action != nil }

  private var trailing: some View {
    HStack(spacing: 10) {
      if let supply = line.supply {
        Pips(filled: supply.left, total: supply.max, spoken: line.spoken ?? "")
      }
      switch line.action {
      case .pause:
        quietButton(Copy.Home.pause, symbol: .unlock, action: openDoor)
          .accessibilityLabel(Copy.Home.pauseSpoken)
      case .lockAgain:
        quietButton(Copy.Home.lockAgain, symbol: .blocked, action: lockAgain)
      case nil:
        EmptyView()
      }
    }
  }

  private func quietButton(_ title: String, symbol: TollSymbol, action: @escaping () -> Void)
    -> some View
  {
    Button(action: action) {
      HStack(spacing: 6) {
        Image(symbol: symbol).unredacted()
          .tollGlyph(13, weight: .semibold)
          .accessibilityHidden(true)
        Text(title)
      }
      .tollType(.smallQuiet, TollColor.label2)
      .padding(.horizontal, 12)
      .frame(minHeight: 32)
      .tollSurface(
        RoundedRectangle(cornerRadius: TollRadius.tag, style: .continuous),
        fill: TollColor.surfaceRaised,
        elevation: .control
      )
      .frame(minHeight: TollSpacing.minTapTarget)
      .contentShape(Rectangle())
    }
    .buttonStyle(.tollPressable)
  }
}
