import Pages
import Promises
import StandIns
import Testing

@testable import HomePages
@testable import SetupPages

/// The line that offers the widget has one evening, the second.
@Suite struct AddWidgetTests {
  private static let first = Night(year: 2026, month: 12, day: 22)

  /// Someone whose first evening was the 22nd, on a day after it.
  private func now(
    _ time: TimeOfDay, after days: Int = 1, _ change: (inout SetupKept) -> Void = { _ in }
  ) -> Snapshot {
    var now = Snapshot.standIn(at: time, night: Self.first.adding(days, in: .current))
    var kept = SetupKept()
    (kept.finished, kept.firstEvening) = (true, Self.first)
    change(&kept)
    now.own[.setup] = kept
    return now
  }

  private func offers(_ now: Snapshot) -> Bool { home(now).rows.contains { $0.id == "add-widget" } }

  @Test func onlyOnTheSecondEvening() {
    for days in [0, 2, 3] { #expect(!offers(now(TimeOfDay(20, 15), after: days)), "\(days)") }
    let page = home(now(TimeOfDay(20, 15)))
    #expect(page.rows.last?.id == "add-widget" && page.rows.last?.name.text == "Add the widget")
    // The rest of that night belongs to the lock, and the morning after to the day.
    #expect(!offers(now(TimeOfDay(1, 14))) && !offers(now(TimeOfDay(9))))
  }

  @Test func goneOnceTheyHaveItOrHaveLooked() throws {
    var evening = now(TimeOfDay(20, 15))
    evening.allowed[.widgetGallery] = true
    #expect(!offers(evening))
    evening.allowed[.widgetGallery] = nil
    var state = Home.start(.tonight, evening)
    let steps = Home.tap(.tap("add-widget"), on: .tonight, &state, evening)
    #expect(steps.last == .go(.widgetOffer))
    guard case .send(.own(let command)) = try #require(steps.first) else {
      Issue.record("nothing is kept")
      return
    }
    // The page was open before that was kept, and a tap on it doesn't take it back.
    var offer = Setup.start(.widgetOffer, evening)
    let isSetups = evening.own.keepSetup(command)
    #expect(isSetups && !offers(evening))
    #expect(Setup.tap(.tap("skip-widget"), on: .widgetOffer, &offer, evening) == [.close])
  }

  @Test func neverBeforeSetupIsDoneNorBesideAQuestion() {
    let evening = TimeOfDay(20, 15)
    #expect(!offers(now(evening) { $0.finished = false }))
    #expect(!offers(now(evening) { $0.firstEvening = nil }))
    var broken = now(evening)
    broken.snagToTell = .crashed
    #expect(home(broken).rows.contains { $0.id == "snag" } && !offers(broken))
  }

  @Test func theFirstEveningIsTheOneAheadOfStart() {
    let day = Self.first
    #expect(Setup.firstEvening(.standIn(at: TimeOfDay(20), night: day)) == day)
    let late = day.adding(1, in: .current)
    #expect(Setup.firstEvening(.standIn(at: TimeOfDay(1), night: day)) == late)
    #expect(Setup.firstEvening(.standIn(at: TimeOfDay(10), night: day)) == late)
  }
}
