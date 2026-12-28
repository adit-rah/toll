import Promises
import Start

/// This app can make a picture or a film of a window, so the pages offer to share one.
@MainActor public final class SharingKeeper: Keeper {
  public let part = "sharing"
  public var changed: () -> Void = {}

  public init() {}

  public func carryOut(_ command: OwnCommand) {}
  public func write(into own: inout OwnState) { own[.sharesWindows] = true }
  public func forget() {}
}
