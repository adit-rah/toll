import Foundation
import Promises
import Testing

@testable import SetupPages

/// What a page says about the lock before the plan has the times, held to what the plan then does.
@Suite struct LockTimeTests {
  private static let both = "Apps will lock 30 minutes before."

  private static func times(_ asleep: TimeOfDay, _ awake: TimeOfDay) -> SleepTimes {
    SleepTimes(asleep: asleep, awake: awake)
  }

  /// Weekends an hour later, much later, later only to bed, earlier, and none.
  static let weekends: [SleepTimes?] = [
    nil, times(.init(0, 30), .init(9)), times(.init(2), .init(10)), times(.init(1), .init(7)),
    times(.init(1), .init(7, 20)), times(.init(22, 30), .init(6)), times(.init(23, 30), .init(9)),
  ]

  /// Through setup with these typed. Setup ends at the plan, which has set the lock.
  private static func typed(_ weekend: SleepTimes?, bed: TimeOfDay? = nil) async -> Phone {
    let phone = await Phone()
    phone.state.kept.answered = true
    if bed != nil {
      phone.state.kept.keepsUp = [.cantStopThinking]
      await phone.carryOut(.plan(.told(question: "keepsUp", answers: ["cantStopThinking"])))
    }
    phone.state.kept.sawApps = true
    await phone.carryOut(.lock(.choose(AppChoice(data: Data([1]), count: 6))))
    phone.state.kept.bed = bed
    phone.state.draft = .init(week: times(.init(23, 30), .init(7)), weekend: weekend)
    phone.page = weekend == nil ? .typeTimes : .weekendTimes
    return phone
  }

  @Test(arguments: weekends, [nil, TimeOfDay(22, 30), .init(23, 30)])
  func thePageSaysWhatThePlanThenDoes(_ weekend: SleepTimes?, _ bed: TimeOfDay?) async throws {
    let phone = await Self.typed(weekend, bed: bed)
    let said = phone.drawn.says.filter {
      $0.hasPrefix("Apps will lock") || $0.hasPrefix("Apps lock 30")
    }
    await phone.tap(weekend == nil ? "use" : "use-both")
    await phone.pastOffers()
    #expect(phone.page == .firstPlan)
    let hours = try #require(phone.lock.usual()?.byWeekday)
    let week = try #require(hours[4]?.lock)
    let end = try #require(hours[6]?.lock)
    let weekBefore = week == TimeOfDay(23)
    let endBefore = weekend.map { end == $0.asleep.adding(-30) } ?? true
    func sentence(_ lock: TimeOfDay, _ isBefore: Bool) -> String {
      let time = phone.snapshot.text(lock)
      return isBefore
        ? "Apps lock 30 min before you sleep, at \(time)." : "Apps will lock at \(time)."
    }
    if weekend == nil {
      #expect(said == [sentence(week, weekBefore)])
    } else {
      // Where weekends are chosen, each half says when the lock shuts and opens.
      let expected = try [(week, 4), (end, 6)].map { lock, evening in
        let unlock = try #require(hours[evening]?.unlock)
        return
          "Apps will lock at \(phone.snapshot.text(lock)) and unlock at \(phone.snapshot.text(unlock))."
      }
      #expect(said == expected)
    }
  }

  /// Their lock is counted from a bed time nobody has asked for yet.
  @Test func nothingIsSaidBeforeTheBedTimeIsKnown() async {
    let phone = await Self.typed(nil)
    phone.state.kept.keepsUp = [.cantStopThinking]
    #expect(!phone.drawn.says.contains { $0.contains("lock") })
    phone.page = .weekendTimes
    #expect(!phone.drawn.says.contains { $0.contains("lock") })
  }

  @Test func theBedPageNamesBothTimesWhenAWeekendIsLater() async throws {
    let phone = await Self.typed(Self.weekends[1], bed: .init(22, 30))
    phone.state.kept.week = Self.times(.init(23, 30), .init(7))
    phone.state.kept.weekend = Self.weekends[1]
    phone.state.draft = nil
    phone.page = .intoBed
    let says = phone.drawn.says
    #expect(!says.contains { $0.contains("before that") })
    #expect(says.contains("Apps will lock at 10:00 pm."))
    #expect(says.contains("Apps will lock at 11:00 pm."))
    await phone.tap("bed-set")
    #expect(phone.lock.usual()?.byWeekday[4]?.lock == TimeOfDay(22))
    #expect(phone.lock.usual()?.byWeekday[6]?.lock == TimeOfDay(23))
  }

  /// From their own nights: Friday runs two hours later, and the lock follows by one.
  @Test func foundWeekendsPastAnHourGiveTheTime() async throws {
    let phone = await Phone()
    phone.sleeps(.init(23, 30), .init(7), weekendLater: 120)
    phone.page = .foundTimes
    let says = phone.drawn.says
    #expect(says.contains("Apps lock 30 min before you sleep, at 11:00 pm."))
    #expect(says.contains("Apps will lock at midnight."))
    #expect(!says.contains(Self.both))
  }

  /// Past what the lock holds, a step back goes to the end of it, and one further away does nothing.
  @Test func aStepFromPastTheEndGoesToIt() {
    let long = Self.times(.init(21), .init(10))
    #expect(long.moving(\.asleep, by: 5)?.asleep == TimeOfDay(21, 30))
    #expect(long.moving(\.awake, by: -5)?.awake == TimeOfDay(9, 30))
    #expect(long.moving(\.asleep, by: -5) == nil && long.moving(\.awake, by: 5) == nil)
    let short = Self.times(.init(4), .init(6))
    #expect(short.moving(\.asleep, by: -5)?.asleep == TimeOfDay(3))
    #expect(short.moving(\.awake, by: 5)?.awake == TimeOfDay(7))
    #expect(short.moving(\.asleep, by: 5) == nil && short.moving(\.awake, by: -5) == nil)
    let end = Self.times(.init(21, 30), .init(10))
    #expect(end.moving(\.asleep, by: -5) == nil && end.moving(\.asleep, by: 5) != nil)
  }

  /// An easier start has the lock 15 minutes before. New times keep that, so the page can't say 30.
  @Test func anEasierStartIsNotCalledThirtyMinutes() async throws {
    let phone = await Self.typed(nil)
    await phone.tap("use")
    await phone.tap("start")
    await phone.carryOut(.plan(.told(question: "easyStart", answers: ["yes"])))
    await phone.carryOut(
      .plan(.usualTimes(asleep: .init(23, 30), awake: .init(7), weekend: false)))
    #expect(phone.hours?.lock == TimeOfDay(23, 15))
    phone.page = .typeTimes
    await phone.put(.step("asleep", 6))
    #expect(phone.drawn.says.contains("Apps will lock at 11:45 pm."))
    await phone.tap("use")
    #expect(phone.hours?.lock == TimeOfDay(23, 45))
  }
}

extension Snapshot {
  func text(_ time: TimeOfDay) -> String {
    Setup.words.locks(time).text.replacingOccurrences(of: "\u{a0}", with: " ")
      .replacingOccurrences(of: "Apps will lock at ", with: "").dropLast().description
  }
}
