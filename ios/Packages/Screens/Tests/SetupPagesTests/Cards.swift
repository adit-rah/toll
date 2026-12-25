import Foundation
import Promises

@testable import Messages

extension Phone {
  /// The two offers that are cards and not the plan's: a nap, and a 10-day test. Everything else they
  /// wait for is true, so only what this person said can keep one back.
  func cards() -> Set<String> {
    let held = calendar
    var history = History()
    history.started = Night(containing: now, in: calendar).adding(-60, in: calendar)
    let messages = Messenger(
      appName: "App", plan: planner, history: history, calendar: { held })
    var ready = snapshot
    ready.now = calendar.date(bySettingHour: 10, minute: 0, second: 0, of: now) ?? now
    ready.facts[.naps] = Fact(true, source: .told, asOf: now)
    ready.facts[.drinksCoffeeLate] = Fact(true, source: .told, asOf: now)
    ready.facts[.nightsKnown] = Fact(28, source: .told, asOf: now)
    let context = messages.context(ready)
    return Set(
      [Recipe.napBefore, .tryNoCoffee].filter { messages.approved($0, context) != nil }.map(\.id))
  }
}
