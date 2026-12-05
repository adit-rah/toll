import SwiftUI
import TollCore
import TollData
import TollUI

/// Dawn on Tonight (D123): Start dawn, or a tap on the reminder at bed, opens the start sheet;
/// Start puts the Dawn screen over everything once the sheet has gone.
struct DawnPresenter: ViewModifier {
  let model: AppModel
  /// The start sheet's night, while it's up.
  @Binding var asking: DawnNight?
  @State private var starting: DawnNight?
  @State private var session: DawnSession?

  func body(content: Content) -> some View {
    content
      .sheet(item: $asking, onDismiss: { present() }) { night in
        DawnStartSheet(
          model: model, night: night,
          start: {
            starting = night
            asking = nil
          },
          cancel: { asking = nil })
      }
      .fullScreenCover(item: $session) { session in
        DawnView(session: session, lockedUntil: lockedUntil)
          .onAppear { session.begin() }
      }
      .onChange(of: model.dawnAsked, initial: true) { _, asked in
        guard asked else { return }
        model.dawnAsked = false
        asking = DawnRules.offer(
          model.state, now: Date(), calendar: .current, oled: model.oled,
          running: model.dawnRunning, config: model.config)
      }
  }

  /// After the sheet has gone, so the screen isn't asked to show while the sheet still leaves.
  private func present() {
    guard starting != nil else { return }
    starting = nil
    // The clock moved on while the sheet was up: Dawn lights the night it is now.
    guard
      let night = DawnRules.night(
        model.state, now: Date(), calendar: .current, config: model.config)
    else { return }
    model.startDawn()
    let next = DawnSession(night: night, config: model.config.dawn, device: .shared) {
      [model] stop in model.stopDawn(stop)
    }
    next.onFinish = { [model] in
      model.dawnGone()
      session = nil
    }
    session = next
  }

  /// "Apps locked until 7:15 am", while the night's block is on.
  private var lockedUntil: Date? {
    model.state.sleepBlock.flatMap { model.state.runtime.active[$0.id] }
  }
}
