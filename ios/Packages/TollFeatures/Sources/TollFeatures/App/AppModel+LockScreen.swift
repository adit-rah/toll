import Foundation
import TollCore
import TollData

/// The Lock Screen (D159): the pause's Live Activity and the widget. The rules are TollCore's
/// `PauseActivity` and `LockScreenTimeline`; this hands iOS what they decide after every change
/// the app sees, a launch after Dusk was closed included.
extension AppModel {
  /// While Dusk runs, a new time zone or a changed clock hands the widget a timeline by the new
  /// calendar at once. With Dusk closed it waits for the next launch, region event or foreground,
  /// or the timeline's next entry (D159).
  func watchClockForLockScreen() {
    #if DEBUG
      if DemoScenario.current != nil { return }
    #endif
    LockScreenAdapter.watchClock { [weak self] in
      LockScreenAdapter.forgetWidget()
      self?.syncLockScreen()
    }
  }

  /// Every change the app sees passes here (`send`, `refresh`): the heads-up's plan, then the
  /// Lock Screen.
  func syncPlans() {
    syncHeadsUp()
    syncLockScreen()
  }

  /// On every foreground, the cold launch's included (D158's `repeated`): the widget's timeline
  /// is handed again, so one that read nothing after a restart shows the line at once.
  func foregroundLockScreen(repeated: Bool) {
    LockScreenAdapter.forgetWidget()
    // A repeated foreground sends nothing, so nothing else would hand it.
    if repeated { syncLockScreen() }
  }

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
    let generation = LockScreenAdapter.nextGeneration()
    Task.detached(priority: .utility) {
      guard await LockScreenAdapter.widgetPlaced() else { return }
      let signature = LockScreenTimeline(state, now: now, calendar: .current, config: config)
        .signature
      await LockScreenAdapter.handWidget(signature, generation: generation)
    }
  }
}
