import EarlyStartsPages
import Promises
import Start

/// That someone said no to the calendar. Held for this run of the app only.
public final class CalendarKeeper: Keeper, MadePart {
  public let part = "calendarDeclined"
  public var changed: () -> Void = {}
  private var asked: [OwnCommand] = []

  public init(_ context: PartContext) {}

  public func carryOut(_ command: OwnCommand) { asked.append(command) }
  public func write(into own: inout OwnState) {
    for command in asked { _ = own.keepCalendarAnswer(command) }
  }
  public func forget() { asked = [] }
}
