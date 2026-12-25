import Foundation
import Promises

/// The soft vibration and the one note when apps lock. Both start off. The app's host stores what
/// `apply` is given and plays what `vibrates` and `playsNote` say.
public enum LockFeel {
  public static let part = "lock-feel"
  static let vibrationKey = OwnKey<Bool>("lock.vibrate")
  static let noteKey = OwnKey<Bool>("lock.note")

  enum Change: Codable, Sendable, Equatable {
    case vibrate(Bool)
    case note(Bool)
  }

  public static func vibrates(_ own: OwnState) -> Bool { own[vibrationKey] ?? false }
  public static func playsNote(_ own: OwnState) -> Bool { own[noteKey] ?? false }

  private static let hiddenKey = OwnKey<Bool>("lock.feel.hidden")

  /// For a host that plays neither yet: a switch that does nothing isn't shown.
  public static func hide(in own: inout OwnState) { own[hiddenKey] = true }
  static func isHidden(_ own: OwnState) -> Bool { own[hiddenKey] ?? false }

  public static func apply(_ command: OwnCommand, to own: inout OwnState) {
    switch command.read(as: Change.self, for: part) {
    case .vibrate(let on): own[vibrationKey] = on
    case .note(let on): own[noteKey] = on
    case nil: break
    }
  }

  static func step(_ row: String, _ on: Bool) -> PageStep? {
    let change: Change? =
      switch row {
      case "vibrate": .vibrate(on)
      case "note": .note(on)
      default: nil
      }
    return change.flatMap { try? OwnCommand(part, $0) }.map { .send(.own($0)) }
  }

  static func rows(_ own: OwnState, _ words: LockSettingsWords) -> [Row] {
    [
      Row("vibrate", words.vibrate, end: .toggle(vibrates(own))),
      Row("note", words.note, end: .toggle(playsNote(own))),
    ]
  }
}
