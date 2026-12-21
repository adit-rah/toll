import SwiftUI
import TollCore
import TollUI

/// Seven nights as seven dots (D65, #103, D138): filled when the block ran, with Health's mark cut
/// out of it when Apple Health has no sleep for the night; hollow when it didn't, with the reason's
/// glyph: away, after the trial, Screen Time off, or simply didn't lock. A pinpoint where there was
/// no night; a dashed ring for nights to come. The shape carries it, never the colour alone, and
/// nothing reads as a miss. The latest night's day is in full colour. The free nights after the
/// trial are drawn a week to a row (D78). With `key`, the two marks that don't name themselves are
/// said in words under the row, only when it holds them.
struct NightDots: View {
  let bars: [HomeSnapshot.Bar]
  var key = false

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      ForEach(Array(stride(from: 0, to: bars.count, by: 7)), id: \.self) { first in
        HStack(spacing: 0) {
          ForEach(first..<min(first + 7, bars.count), id: \.self) { index in
            let bar = bars[index]
            VStack(spacing: 6) {
              NightDot(dot: bar.dot)
              Text(bar.day)
                .tollType(.micro, bar.isLatest ? TollColor.label : TollColor.label2)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(NightSpoken.label(bar))
          }
        }
        .tollChartTypeLimit()
      }
      if key {
        // Read by VoiceOver too: Health's line says what the dot's words can't, that a night may
        // simply not have been recorded.
        ForEach(bars.keys, id: \.self) { mark in
          Footnote(
            mark.text, symbol: mark == .notLocked ? TollSymbol.notLocked : TollSymbol.noHealthSleep)
        }
      }
    }
  }
}

private struct NightDot: View {
  let dot: HomeSnapshot.Bar.Dot
  private static let side: CGFloat = 24
  @Environment(\.colorScheme) private var scheme
  @Environment(\.night) private var isNight
  @Environment(\.colorSchemeContrast) private var contrast
  @Environment(\.displayScale) private var scale

  var body: some View {
    switch dot {
    case .ran:
      filledDot
    case .ranWithoutSleep:
      filledDot
        .overlay {
          Image(symbol: .noHealthSleep).unredacted()
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(TollColor.onAccent)
        }
    case .hollow(let mark):
      Circle()
        .strokeBorder(TollColor.label3, lineWidth: 1.5)
        .overlay {
          Image(symbol: symbol(mark)).unredacted()
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(TollColor.label2)
        }
        .frame(width: Self.side, height: Self.side)
    case .noNight:
      Circle().fill(TollColor.bar).frame(width: 5, height: 5).frame(
        width: Self.side, height: Self.side)
    case .ahead:
      Circle()
        .strokeBorder(TollColor.bar, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
        .frame(width: Self.side, height: Self.side)
    }
  }

  private var filledDot: some View {
    let dark = scheme == .dark
    let glow = !isNight && dark && contrast != .increased
    return Circle()
      .fill(TollColor.accent)
      .overlay {
        if !isNight && contrast != .increased {
          Circle().fill(
            LinearGradient(
              stops: [
                .init(color: Color.white.opacity(dark ? 0.22 : 0.12), location: 0),
                .init(color: .clear, location: 0.55),
              ],
              startPoint: .top, endPoint: .bottom))
          Circle().strokeBorder(
            LinearGradient(
              colors: [Color.white.opacity(dark ? 0.20 : 0.14), .clear],
              startPoint: .top, endPoint: .bottom),
            lineWidth: 1 / scale)
        }
      }
      .shadow(color: glow ? TollColor.accent.opacity(0.28) : .clear, radius: 6, y: 1)
      .frame(width: Self.side, height: Self.side)
  }

  private func symbol(_ mark: HomeSnapshot.Bar.Mark) -> TollSymbol {
    switch mark {
    case .notLocked: .notLocked
    case .away: .away
    case .off: .off
    case .noScreenTime: .screenTime
    }
  }
}

/// What VoiceOver says for a night (design §4): never the colour or the shape alone, and no count,
/// so each card keeps one number.
enum NightSpoken {
  static func label(_ bar: HomeSnapshot.Bar) -> String {
    let state: String =
      switch bar.night {
      case .stopped: bar.noSleep ? Copy.Home.noSleepSpoken : Copy.Home.blockedSpoken
      case .missed: Copy.Home.missedSpoken
      case .away: Copy.Home.awaySpoken
      case .off: Copy.Home.offNight
      case .noScreenTime: Copy.Home.noScreenTimeSpoken
      case .noBlock: Copy.Home.noBlockSpoken
      case .ahead: Copy.Home.aheadSpoken
      }
    return "\(bar.day), \(state)"
  }
}

/// A number and what it counts.
struct Stat: View {
  let value: String
  let label: String
  var symbol: TollSymbol?

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack(alignment: .firstTextBaseline, spacing: 6) {
        if let symbol {
          Image(symbol: symbol).unredacted()
            .tollGlyph(15, weight: .medium)
            .foregroundStyle(TollColor.label2)
            .accessibilityHidden(true)
        }
        Text(value).tollType(.stat, TollColor.label).contentTransition(.numericText())
      }
      Text(label).tollType(.caption, TollColor.label2).fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }
}
