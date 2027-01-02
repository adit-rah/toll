import Alarm
import Foundation
import Pages
import Promises
import Testing

/// What's turned on in setup is turned on for good, by the same parts as everywhere else.
@MainActor @Suite struct TurnedOnTests {
  private func atTheOffers() async -> Someone {
    let someone = Someone()
    someone.hasDoors = true
    await someone.launch()
    for tap in ["begin", "answered", "type", "use", "choose"] { await someone.tap(tap) }
    #expect(someone.pageID.rawValue == "setup-offers")
    return someone
  }

  private func end(_ id: String, _ someone: Someone) -> Row.End? {
    for case .rows(let rows) in someone.page?.parts ?? [] {
      if let row = rows.first(where: { $0.id == id }) { return row.end }
    }
    return nil
  }

  private func rings(_ someone: Someone) -> [TimeOfDay] {
    let all = someone.iPhone.state.withLock { $0.alarms.values.compactMap(\.rings) }
    let calendar = someone.iPhone.calendar
    let times = all.map { ring -> TimeOfDay in
      switch ring {
      case .weekly(_, let time), .next(let time): return time
      case .once(let date):
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
      }
    }
    return Set(times).sorted { $0.minutes < $1.minutes }
  }

  /// Setup says the time before the plan is asked for its own.
  @Test func theReminderComesWhenTheOfferSaid() async throws {
    let someone = await atTheOffers()
    for case .rows(let rows) in someone.page?.parts ?? [] {
      let said = rows.first { $0.id == "reminder" }?.detail?.text ?? ""
      #expect(said.hasPrefix("At 10:50\u{a0}pm, 10"), "\(said)")
    }
    await someone.tap("reminder")
    #expect(end("reminder", someone) == .done(Phrase("On")))
    await someone.tap("offered")
    await someone.tap("start")
    let lines = someone.host.snapshot().plan?.lines ?? []
    let lock = try #require(lines.first { $0.kind == .lock }?.time)
    let reminder = try #require(lines.first { $0.kind == .reminder }?.time)
    #expect(lock == TimeOfDay(23) && reminder == TimeOfDay(22, 50))
  }

  @Test func theAlarmIsInIPhoneAsSoonAsItSaysOn() async {
    let someone = await atTheOffers()
    await someone.tap("alarm")
    await someone.host.settled()
    #expect(end("alarm", someone) == .done(Phrase("On")))
    #expect(rings(someone) == [TimeOfDay(7)])
    await someone.tap("offered")
    await someone.tap("start")
    await someone.host.settled()
    #expect(someone.pageID == .tonight && rings(someone) == [TimeOfDay(7)])
    await someone.launch()
    #expect(rings(someone) == [TimeOfDay(7)])
  }

  @Test func anAlarmIPhoneRefusesIsNotSaidToBeOn() async {
    let someone = await atTheOffers()
    someone.iPhone.set { $0.refusesAlarms = true }
    await someone.tap("alarm")
    await someone.host.settled()
    #expect(end("alarm", someone) == .opens(nil) && rings(someone).isEmpty)
    await someone.tap("offered")
    await someone.tap("start")
    #expect(someone.pageID == .tonight)
  }

  /// The first evening says they're done, and offers a view once.
  @Test func tonightSaysNothingMoreIsNeeded() async {
    let someone = await atTheOffers()
    await someone.tap("offered")
    await someone.tap("start")
    #expect(someone.page?.shown.contains("You’re all set. Apps lock at") == true)
    #expect(someone.page?.shown.contains("Choose another view") == true)
    await someone.tap("first-window")
    await someone.act(.choose("window", "sea"))
    await someone.tap("hang")
    #expect(someone.pageID == .tonight)
    #expect(someone.page?.shown.contains("Choose another view") == false)
    someone.wait(till: 12)
    someone.wait(till: 12)
    await someone.front()
    #expect(someone.page?.shown.contains("You’re all set. Apps lock at") == false)
  }
}
