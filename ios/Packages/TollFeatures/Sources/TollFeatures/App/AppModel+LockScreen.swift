import Foundation
import TollCore
import TollData

/// The Lock Screen (D159): the pause's Live Activity and the widget. The rules are TollCore's
/// `PauseActivity` and `LockScreenTimeline`; this hands iOS what they decide after every change
/// the app sees, a launch after Dusk was closed included.
extension AppModel {
  func syncLockScreen() {
    #if DEBUG
      if DemoScenario.current != nil { return }
    #endif
    let now = Date()
    LockScreenAdapter.sync(PauseActivity.wanted(state, now: now, config: config))
    // The timeline runs the engine ahead many times: off the main thread, and only for a widget
    // that's there.
    let state = state
    let config = config
    Task.detached(priority: .utility) {
      guard await LockScreenAdapter.widgetPlaced() else { return }
      let signature = LockScreenTimeline(state, now: now, calendar: .current, config: config)
        .signature
      await LockScreenAdapter.handWidget(signature)
    }
  }
}
