import SwiftUI
import TollCore
import TollUI

/// What a tap shows on the Dawn screen, dimly, in the top third where the rise reaches last: the
/// time, when dawn starts (or when full light comes, once it has), how long apps stay locked, and
/// Hold to leave, which counts down in words while held (design §2.5). During the rise the words
/// sit on a patch of black, so they stay readable however far the light has come.
struct DawnInfo: View {
  let session: DawnSession
  var lockedUntil: Date?
  @State private var holding: Date?

  var body: some View {
    GeometryReader { proxy in
      TimelineView(.periodic(from: .now, by: 1)) { _ in
        let now = session.clock()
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
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(
          DawnColor.night.opacity(session.phase == .dark ? 0 : 0.85),
          in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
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

  /// "Hold to leave", then "Leaving in 3", 2, 1 while held; letting go puts the words back.
  private func hold(now: Date) -> some View {
    let hold = session.config.holdSeconds
    let left = holding.map { max(1, hold - Int(now.timeIntervalSince($0))) }
    return Text(left.map(Copy.Dawn.leavingIn) ?? Copy.Dawn.holdToLeave)
      .tollType(.quiet, DawnColor.dim)
      .contentTransition(.numericText(countsDown: true))
      .animation(Motion.stateChange, value: left)
      .padding(.horizontal, 20)
      .frame(minHeight: TollSpacing.minTapTarget)
      .overlay(
        RoundedRectangle(cornerRadius: TollRadius.chip, style: .continuous)
          .strokeBorder(DawnColor.dim.opacity(0.4), lineWidth: 1)
      )
      .contentShape(RoundedRectangle(cornerRadius: TollRadius.chip, style: .continuous))
      .onLongPressGesture(minimumDuration: Double(hold), maximumDistance: 40) {
        session.leave()
      } onPressingChanged: { pressing in
        holding = pressing ? session.clock() : nil
        // Held words stay up past the tap's 10 seconds.
        if pressing { session.tap() }
      }
  }
}
