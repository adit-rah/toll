import LockSettingsPages
import Promises
import Start

/// Nothing vibrates or plays when apps lock yet, so the two switches aren't offered.
@MainActor public final class LockFeelKeeper: Keeper {
  public let part = LockFeel.part
  public var changed: () -> Void = {}

  public init() {}

  public func carryOut(_ command: OwnCommand) {}
  public func write(into own: inout OwnState) { LockFeel.hide(in: &own) }
  public func forget() {}
}
