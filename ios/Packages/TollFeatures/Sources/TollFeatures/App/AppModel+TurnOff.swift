import Foundation
import TollCore

/// Turning Dusk off and on (D141): the rules are `TurnOffRules` in TollCore. Each is one command;
/// `send` hands iOS the heads-ups and Dawn's reminders again, without the nights while off.
extension AppModel {
  /// Settings' sheet. Refused while something is locked; the sheet says so.
  @discardableResult
  func turnOff(_ length: DuskOff.Length) -> CommandError? {
    send(.edit, [.turnOff(length)])
  }

  /// Tonight's button or Settings' row: at once, whatever the time.
  func turnOn() {
    send(.edit, [.turnOn])
  }

  /// Settings' row as it stands now.
  var turnOffRow: TurnOffRules.Row {
    TurnOffRules.row(state, now: now, calendar: .current)
  }
}
