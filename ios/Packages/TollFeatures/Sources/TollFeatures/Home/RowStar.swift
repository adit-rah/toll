import SwiftUI
import TollCore
import TollUI

/// Last night's star on its folded row, on the first morning and landmark mornings (D155): the
/// star that would otherwise wait on Your sleep to be found. A tap opens Your sleep at the sky.
/// It brightens from nothing over 450 ms the first time it is shown anywhere, as Your sky's newest
/// star does (design §2.5), and never again for that night: Your sleep and this row keep one count
/// (`SkySeen`). With Reduce Motion it is simply there. Nothing about it pulses or repeats.
struct RowStar: View {
  let night: Morning
  /// The band's hidden copy, which only holds room, draws it without arriving or counting it seen.
  var live = true
  let open: () -> Void
  @State private var shown: Double
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  /// Its tap target, and the room the row's words leave for it.
  static let room = TollSpacing.minTapTarget

  init(night: Morning, live: Bool = true, open: @escaping () -> Void) {
    self.night = night
    self.live = live
    self.open = open
    _shown = State(initialValue: live && night.newStarArrives(seen: SkySeen.count) ? 0 : 1)
  }

  var body: some View {
    Button(action: open) {
      Image(symbol: .sky).unredacted()
        .tollGlyph(15, weight: .semibold)
        .foregroundStyle(TollColor.accent)
        .opacity(shown)
        .frame(minWidth: Self.room, minHeight: Self.room)
        .contentShape(Rectangle())
    }
    .buttonStyle(.tollPressable)
    .accessibilityLabel(Copy.Morning.newStar)
    .accessibilityHint(Copy.Morning.newStarHint)
    .accessibilityIdentifier("tonight.lastNight.star")
    .onAppear(perform: arrive)
    #if DEBUG
      .task {
        guard live, DemoScenario.arriving else { return }
        while !Task.isCancelled {
          try? await Task.sleep(for: .seconds(3))
          shown = 0
          try? await Task.sleep(for: .seconds(1))
          withAnimation(Motion.firstAppearance) { shown = 1 }
        }
      }
    #endif
  }

  private func arrive() {
    guard live, let star = night.newStar else { return }
    SkySeen.count = max(SkySeen.count, star)
    guard shown == 0 else { return }
    if reduceMotion {
      shown = 1
    } else {
      withAnimation(Motion.firstAppearance) { shown = 1 }
    }
  }
}
