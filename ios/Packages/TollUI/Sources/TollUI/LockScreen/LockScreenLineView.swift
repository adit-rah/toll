import SwiftUI
import TollCore

/// The Lock Screen widget (D159): Tonight's state in one line, led by Tonight's own glyph for it,
/// and another block on under it. iOS draws Lock Screen widgets in its own tint, so the glyph and
/// the words carry the meaning, never a colour.
public struct LockScreenLineView: View {
  public enum Shape: Sendable {
    /// The rectangle under the clock: the glyph and the line, and another block's line.
    case rectangular
    /// The line above the clock: glyph and words only, as iOS allows there.
    case inline
  }

  let line: LockScreenLine
  let shape: Shape

  public init(line: LockScreenLine, shape: Shape) {
    self.line = line
    self.shape = shape
  }

  public var body: some View {
    switch shape {
    case .inline:
      Label {
        Text(line.text)
      } icon: {
        Image(symbol: Self.symbol(line.glyph))
      }
      .dynamicTypeSize(...LockScreenTextSize.widget)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(line.spoken)
    case .rectangular:
      VStack(alignment: .leading, spacing: 2) {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
          Image(symbol: Self.symbol(line.glyph))
            .tollGlyph(15, weight: .semibold, relativeTo: .headline)
          Text(line.text)
            .tollType(.rowTitle)
            .lineLimit(2)
            .minimumScaleFactor(0.6)
        }
        if let other = line.other {
          Text(other)
            .tollType(.detail)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .dynamicTypeSize(...LockScreenTextSize.widget)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(line.spoken)
    }
  }

  /// Tonight's glyph for its state (design §2.6); the moon with nothing to show.
  public static func symbol(_ glyph: LockScreenLine.Glyph) -> TollSymbol {
    switch glyph {
    case .later: .later
    case .locked: .blocked
    case .paused: .unlock
    case .away: .away
    case .off: .off
    case .broken: .broken
    case .night: .sleep
    }
  }
}
