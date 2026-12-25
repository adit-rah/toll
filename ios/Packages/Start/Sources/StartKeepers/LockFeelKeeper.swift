import LockSettingsPages
import Promises
import Start

/// The lock's two switches. Held for this run of the app only: nothing vibrates or plays yet.
@MainActor public final class LockFeelKeeper: Keeper {
  public let part = LockFeel.part
  public var changed: () -> Void = {}
  private var asked: [OwnCommand] = []

  public init() {}

  public func carryOut(_ command: OwnCommand) { asked.append(command) }

  public func write(into own: inout OwnState) {
    for command in asked { LockFeel.apply(command, to: &own) }
  }

  public func forget() { asked = [] }
}
