import Foundation
import TollCore
import TollData

/// Dawn (D123): the rules are `DawnRules` and `DawnLight` in TollCore; the screen, battery and heat
/// are `DawnDevice`'s. This turns it on and off, records the night's run and asks iOS for the
/// reminder.
extension AppModel {
  /// The phone's black is dark: Dawn is offered.
  var oled: Bool { DawnDevice.shared.oled(config) }

  /// What Tonight needs about Dawn that the state file doesn't hold.
  var dawnContext: DawnContext {
    DawnContext(oled: oled, running: dawnRunning, turnedOn: dawnTurnedOn)
  }

  func dawnPower() -> DawnPower { DawnDevice.shared.power() }

  /// Tonight's offer or Settings' switch. From the offer, the band then says it's on, once.
  func turnOnDawn(fromOffer: Bool = false) {
    send(.edit, [.dawn(.on(true))])
    if fromOffer { dawnTurnedOn = true }
  }

  func turnOffDawn() {
    send(.edit, [.dawn(.on(false))])
  }

  /// Settings' Remind me at bed. iOS asks the first time, as for the heads-up; after a denial
  /// only iOS Settings can allow it.
  func remindDawn(_ on: Bool) async {
    send(.edit, [.dawn(.reminder(on))])
    guard on else { return }
    if notifications == nil { notifications = await NotificationAdapter.permission() }
    if notifications == .notAsked { notifications = await NotificationAdapter.request() }
    syncHeadsUp()
  }

  /// Start on the sheet: this night's run begins, and the Dawn screen comes up.
  func startDawn() {
    send(.edit, [.dawn(.start)])
    dawnRunning = true
  }

  /// The Dawn screen ended: held to leave, Done, the morning over, Dusk closed, the battery or
  /// the heat. Only the night's first stop is kept.
  func stopDawn(_ stop: DawnRun.Stop) {
    send(.edit, [.dawn(.stop(stop))])
  }

  /// The Dawn screen is gone.
  func dawnGone() {
    dawnRunning = false
  }

  /// A run left open with no Dawn screen up (the app was ended without going to the background
  /// first) was closed, as far as anyone can tell now.
  func closeDawnLeftOpen() {
    guard !dawnRunning, state.dawn.run?.isOpen == true else { return }
    stopDawn(.closed)
  }
}
