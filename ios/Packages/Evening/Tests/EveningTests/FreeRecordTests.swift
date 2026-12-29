import Foundation
import PlanEngine
import Promises
import Testing

@testable import Evening

/// How long free time was on past nights, which looking back says.
struct FreeRecordTests {
  private typealias Free = FreeTimeTests
  private static let night = FreeTimeTests.nights[0]
  private static var next: Night { night.adding(1, in: Free.calendar) }

  private func planner() async -> Planner {
    await Free.planner(lock: .init(23, 10), free: (.init(21, 30), .init(22, 30)), on: Self.night)
  }

  private func seen(_ planner: Planner, _ night: Night, _ hour: Int, _ minute: Int = 0) -> Snapshot
  {
    Free.snapshot(planner, at: Free.at(night, hour, minute))
  }

  @Test func aNightCountsOnceItIsOver() async {
    let planner = await planner()
    var kept = EveningKept()
    kept.note(seen(planner, Self.night, 20))
    #expect(kept.minutes(by: Free.at(Self.night, 22)) == [])
    #expect(kept.minutes(by: Free.at(Self.night, 23)) == [.init(night: Self.night, minutes: 60)])
  }

  @Test func theAnswerGoesWithItsEvening() async {
    let planner = await planner()
    var kept = EveningKept()
    kept.note(seen(planner, Self.night, 20))
    let morning = seen(planner, Self.night, 8)
    let told = kept.apply(.freeTimeWas(wellSpent: true), morning)
    #expect(told)
    #expect(kept.minutes(by: Free.at(Self.next, 8)).map(\.well) == [true])
  }

  @Test func theMorningAfterStillWritesItDown() async {
    let planner = await planner()
    var kept = EveningKept()
    kept.note(seen(planner, Self.night, 8))
    let morning = Self.night.adding(1, in: Free.calendar)
    #expect(kept.minutes(by: Free.at(morning, 8)).map(\.minutes) == [60])
  }

  @Test func endingItEarlyIsWhatIsKept() async {
    let planner = await planner()
    var kept = EveningKept()
    let during = seen(planner, Self.night, 22)
    let ended = kept.apply(.endFreeTime, during)
    #expect(ended)
    kept.note(during)
    // The next morning's look, which knows nothing of the tap, changes nothing.
    kept.tonight = nil
    kept.note(seen(planner, Self.night, 8))
    #expect(kept.minutes(by: Free.at(Self.next, 8)).map(\.minutes) == [30])
  }

  @Test func appsLockedEarlyCutItShort() async {
    let planner = await planner()
    var kept = EveningKept()
    kept.note(seen(planner, Self.night, 20))
    var later = seen(planner, Self.next, 13)
    let lock = Free.at(Self.night, 23, 10)
    let record = NightRecord(
      night: Self.night, planned: Span(lock: lock, unlock: lock.addingTimeInterval(8 * 3600)),
      start: .early(minutes: 80), end: .onTime, version: 1)
    later.past = [PastNight(Self.night, record)]
    kept.note(later)
    #expect(kept.minutes(by: later.now).first { $0.night == Self.night }?.minutes == 20)
  }

  @Test func itIsKeptThreeWeeksAndForgottenWhenAsked() async {
    let planner = await planner()
    var kept = EveningKept()
    for day in 0..<30 {
      kept.note(seen(planner, Self.night.adding(day, in: Free.calendar), 20))
    }
    #expect(kept.evenings.count == 21)
    #expect(kept.evenings.first?.night == Self.night.adding(9, in: Free.calendar))
    let forgotten = kept.apply(.forgetFreeTime, seen(planner, Self.night, 20))
    #expect(forgotten)
    #expect(kept.evenings.isEmpty)
  }
}
