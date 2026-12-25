import CantSleepPages
import Promises
import Start

/// Who someone chose to be first on "Call or text for help".
@MainActor public final class HelpKeeper: Keeper {
  public let part = HelpCommand.part
  public var changed: () -> Void = {}
  private let choices: NightChoices
  /// Only until the pages have had it: calling someone once leaves nothing behind.
  private var picked: SomeoneToCall?

  public init(_ choices: NightChoices) { self.choices = choices }

  /// Who was just chosen from iPhone's contacts.
  public func pick(_ person: SomeoneToCall?) { picked = person }

  public func carryOut(_ command: OwnCommand) {
    guard case .callFirst(let person) = command.read(as: HelpCommand.self, for: part) else {
      return
    }
    picked = nil
    choices.change { $0.callFirst = person }
  }

  public func write(into own: inout OwnState) {
    own.callFirst = choices.value.callFirst
    own.justPicked = picked
  }

  public func forget() {
    picked = nil
    choices.forget()
  }
}
