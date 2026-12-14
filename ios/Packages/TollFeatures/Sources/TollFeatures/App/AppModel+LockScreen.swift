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
    let timeline = LockScreenTimeline(state, now: now, calendar: .current, config: config)
    guard timeline.differs(from: widgetTimeline) else { return }
    widgetTimeline = timeline
    LockScreenAdapter.reloadWidget()
  }
}
