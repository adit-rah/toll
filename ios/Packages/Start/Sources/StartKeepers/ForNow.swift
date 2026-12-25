import EarlyStartsPages
import PlanPages
import Promises
import QuestionPages
import Start
import SundayPages

/// What a page asked to have remembered, held for this run of the app only.
@MainActor public final class ForNow: Keeper {
  public let part: String
  public var changed: () -> Void = {}
  private let keep: (inout OwnState, OwnCommand) -> Void
  private var asked: [OwnCommand] = []

  private init(_ part: String, _ keep: @escaping (inout OwnState, OwnCommand) -> Void) {
    self.part = part
    self.keep = keep
  }

  public static var all: [ForNow] {
    [
      ForNow("sunday") { _ = $0.keepSunday($1) },
      ForNow("leaving") { _ = $0.keepLeaving($1) },
      ForNow("keptTimes") { _ = $0.keepTime($1) },
      ForNow("calendarDeclined") { _ = $0.keepCalendarAnswer($1) },
    ]
  }

  public func carryOut(_ command: OwnCommand) { asked.append(command) }
  public func write(into own: inout OwnState) {
    for command in asked { keep(&own, command) }
  }
  public func forget() { asked = [] }
}
