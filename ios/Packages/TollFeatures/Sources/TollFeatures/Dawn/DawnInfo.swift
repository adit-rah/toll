import SwiftUI
import TollCore
import TollUI

/// What a tap shows on the Dawn screen, dimly, in the top third where the rise reaches last: the
/// time, when dawn starts (or when full light comes, once it has), how long apps stay locked, and
/// Hold to leave, which counts down with a smooth fill while held (design §2.5). During the rise
/// the words sit inside a feathered atmospheric scrim with a delicate warm-rose rim.
struct DawnInfo: View {
  let session: DawnSession
  var lockedUntil: Date?
  @State private var holding: Date?
  @Environment(\.displayScale) private var displayScale

  var body: some View {
    GeometryReader { proxy in
      TimelineView(.periodic(from: .now, by: 1)) { _ in
        let now = session.clock()
        let rising = session.phase != .dark
        let card = RoundedRectangle(cornerRadius: 20, style: .continuous)
        VStack(spacing: 10) {
          HeroTime(now, color: DawnColor.dim, suffixColor: DawnColor.dim)
          VStack(spacing: 4) {
            ForEach(lines, id: \.self) { line in
              Text(line).tollType(.heroLine, DawnColor.dim)
            }
          }
          .multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
          hold(now: now).padding(.top, 18)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 18)
        .background {
          if rising {
            // Dark enough for 4.5:1 on the words over full light, held or not.
            card.fill(DawnColor.night.opacity(0.9))
              .shadow(color: DawnColor.night.opacity(0.55), radius: 22, y: 6)
          }
        }
        .overlay {
          if rising {
            card.strokeBorder(
              LinearGradient(
                colors: [DawnColor.dim.opacity(0.32), DawnColor.dim.opacity(0.08)],
                startPoint: .top, endPoint: .bottom),
              lineWidth: 1 / displayScale)
          }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, proxy.size.height * 0.14)
      }
    }
    .padding(.horizontal, 16)
    // The screen's one element already says all of it; Leave dawn is its action.
    .accessibilityHidden(true)
  }

  private var lines: [String] {
    let night = session.night
    let next =
      session.stopped.map(Copy.Dawn.stoppedNow)
      ?? (session.phase == .dark
        ? Copy.Dawn.dawnAt(Copy.time(night.dawn)) : Copy.Dawn.fullBy(Copy.time(night.end)))
    return [next, lockedUntil.map { Copy.Dawn.lockedUntil(Copy.time($0)) }].compactMap { $0 }
  }

  /// "Hold to leave", then "Leaving in 3", 2, 1 while held with a smooth progress fill.
  private func hold(now: Date) -> some View {
    let holdSeconds = max(1, session.config.holdSeconds)
    let elapsed = holding.map { max(0, now.timeIntervalSince($0)) } ?? 0
    let left = holding.map { _ in max(1, holdSeconds - Int(elapsed)) }
    let shape = RoundedRectangle(cornerRadius: TollRadius.chip, style: .continuous)
    return Text(left.map(Copy.Dawn.leavingIn) ?? Copy.Dawn.holdToLeave)
      .tollType(.quiet, DawnColor.dim)
      .contentTransition(.numericText(countsDown: true))
      .animation(Motion.stateChange, value: left)
      .padding(.horizontal, 20)
      .frame(minHeight: TollSpacing.minTapTarget)
      .background {
        GeometryReader { proxy in
          shape.fill(DawnColor.dim.opacity(0.06))
          if holding != nil {
            Rectangle()
              .fill(DawnColor.dim.opacity(0.11))
              .frame(width: proxy.size.width * min(1, elapsed / Double(holdSeconds)))
              .animation(.linear(duration: 1.0), value: left)
          }
        }
        .clipShape(shape)
      }
      .overlay(shape.strokeBorder(DawnColor.dim.opacity(0.42), lineWidth: 1))
      .contentShape(shape)
      .onLongPressGesture(minimumDuration: Double(holdSeconds), maximumDistance: 40) {
        session.leave()
      } onPressingChanged: { pressing in
        holding = pressing ? session.clock() : nil
        // Held words stay up past the tap's 10 seconds.
        if pressing { session.tap() }
      }
  }
}
