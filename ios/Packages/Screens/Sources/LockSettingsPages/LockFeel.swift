import Foundation
import Pages
import Promises

/// The soft vibration and the one note when someone locks with a tap. The vibration starts on and the
/// note off. The app's host stores what `apply` is given and plays what `vibrates` and `playsNote` say.
public enum LockFeel {
  public static let part = "lock-feel"

  /// What's kept of the two switches. Nil is one that was never touched.
  public struct Kept: Codable, Sendable, Equatable {
    public var vibrate: Bool?
    public var note: Bool?

    public init(vibrate: Bool? = nil, note: Bool? = nil) {
      self.vibrate = vibrate
      self.note = note
    }
  }

  /// Named for the part, which is how a keeper finds it.
  static let keptKey = OwnKey<Kept>(part)

  enum Change: Codable, Sendable, Equatable {
    case vibrate(Bool)
    case note(Bool)
  }

  public static func vibrates(_ own: OwnState) -> Bool { own[keptKey]?.vibrate ?? true }
  public static func playsNote(_ own: OwnState) -> Bool { own[keptKey]?.note ?? false }

  @discardableResult
  public static func apply(_ command: OwnCommand, to own: inout OwnState) -> Bool {
    guard let change = command.read(as: Change.self, for: part) else { return false }
    var kept = own[keptKey] ?? Kept()
    switch change {
    case .vibrate(let on): kept.vibrate = on
    case .note(let on): kept.note = on
    }
    own[keptKey] = kept
    return true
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
