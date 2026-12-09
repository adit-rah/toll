import Foundation
import TollCore
import TollData
import TollScreenTime

/// Before bed's helpers (D80): the rules are TollCore's; these send the person's choices, leave the
/// private log line the night record reads, and start or stop the tone.
extension AppModel {
  /// The breath's length now: Settings' choice, within its range.
  var breathMinutes: Int { state.helpers.breath(config) }

  /// A helper opened from the sheet: one log line, so the night record can say which (D62).
  func openHelper(_ helper: Helper) {
    send(helper.cause)
    if helper == .breathe { startBreath() }
  }

  /// The tone, or without sound the swell felt in the hand (D140), as the person last chose. A
  /// phone that can't play haptics keeps the tone.
  var breathSilent: Bool {
    #if DEBUG
      // The simulator plays no haptics; a demo shows the page as a phone would.
      if DemoScenario.current != nil { return state.helpers.silent }
    #endif
    return state.helpers.silent && BreathFeel.available
  }

  func startBreath() {
    #if DEBUG
      if DemoScenario.current != nil { return }
    #endif
    let breath = Breath(minutes: breathMinutes, config: config)
    if breathSilent {
      BreathFeel.shared.start(breath, config: config.helpers)
    } else {
      BreathTone.shared.start(breath, config: config.helpers)
    }
  }

  func stopBreath() {
    BreathTone.shared.stop()
    BreathFeel.shared.stop()
  }

  /// The breathing page's link (D140): kept for next time, and the breath starts over the new way.
  func setBreathSilent(_ silent: Bool) {
    var helpers = state.helpers
    helpers.silent = silent
    send(.edit, [.helpers(helpers)])
    stopBreath()
    startBreath()
  }

  /// Settings › Sleep's "Save" (#144), in one change: the night's hours if they moved and both
  /// buffers (held while the night is on, B-3), and the helpers' switch and breath, at once.
  func saveSleep(
    _ sleep: Block?, before: (Gap.Setting, Int), after: (Gap.Setting, Int), helpers: Helpers
  ) {
    let hours: [Command] = sleep.map { [.saveBlock(Blocklist.counted($0))] } ?? []
    send(
      .edit,
      hours + [
        .buffer(.before, before.0, target: before.1), .buffer(.after, after.0, target: after.1),
        .helpers(helpers),
      ])
  }
}
