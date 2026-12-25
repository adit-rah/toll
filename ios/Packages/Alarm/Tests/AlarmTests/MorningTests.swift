import Foundation
import Promises
import StandIns
import Testing

@testable import Alarm

/// The one answer for each of the next 7 mornings, from what the plan gives.
struct MorningTests {
  let phone = FakePhone()
  let calendar = People.losesTrack.calendar
  let seven = TimeOfDay(7)

  /// With the plan's own list, as the app has it.
  private func planned(
    _ hour: Int = 18, usual: @escaping (Night) -> TimeOfDay? = { _ in .init(7) },
    early: PlannedWake.Early? = nil, choices: AlarmChoices = .init()
  ) -> Snapshot {
    var now = someone(hour, choices: choices)
    let list = (-1...7).map { offset in
      let one = night.adding(offset, in: calendar)
      return PlannedWake(one, usual: usual(one), early: offset == 0 ? early : nil)
    }
    now.facts[.plannedWakes] = Fact(list, source: .told, asOf: now.now)
    return now
  }

  private func update(_ now: Snapshot) async -> Snapshot {
    now.knowing(await Alarms(phone).update(for: now))
  }

  private func rings(_ now: Snapshot) -> [Date?] {
    (now.alarmMornings ?? []).map { if case .rings(let at) = $0.answer { at } else { nil } }
  }

  private func whys(_ now: Snapshot) -> [AlarmMorning.Why?] {
    (now.alarmMornings ?? []).map { if case .none(let why) = $0.answer { why } else { nil } }
  }

  @Test func sevenMorningsEachWithItsTime() async {
    let now = await update(planned())
    #expect(rings(now) == (24...30).map { moment($0, 7) })
    #expect(now.alarmMornings?.first?.night == night)
    #expect(now.alarmWeek == .everyDay(seven))
    // After this morning's has rung, the seven begin with tomorrow's.
    let later = await update(snapshot(moment(24, 7, 1)))
    #expect(rings(later).first == moment(25, 7))
    #expect(rings(later).count == 7)
  }

  @Test func eachReasonForNoAlarmIsItsOwn() {
    var now = planned(usual: { _ in nil })
    #expect(whys(now) == Array(repeating: .neverChosen, count: 7))
    now.plan = Plan(lines: [], leftOut: [.init(.alarm, .theyRemovedIt)], from: .typed)
    #expect(whys(now) == Array(repeating: .takenOut, count: 7))
    let skipped = planned(choices: .init(once: .init(night, nil)))
    #expect(whys(skipped).first == .skipped)

    var asked = planned()
    asked.allowed = [:]
    #expect(whys(asked).first == .notAsked(moment(24, 7)))
    asked.allowed = [.alarms: false]
    #expect(whys(asked).first == .notAllowed(moment(24, 7)))
    asked.allowed = [.alarms: true]
    asked.facts[.alarmsHeld] = Fact(
      .init(rings: [moment(25, 7)], trouble: .notSet), source: .told, asOf: asked.now)
    #expect(whys(asked).first == .refused(moment(24, 7)))
    #expect(rings(asked)[1] == moment(25, 7))
    #expect(asked.alarmWeek == nil)
    asked.facts[.plannedWakes] = nil
    asked.plan = nil
    #expect(asked.alarmMornings == nil)
  }

  @Test func theWeekIsOnlySaidWhenEveryMorningIsSo() async {
    let saturday = { (night: Night) in night.isWeekend(in: calendar) ? TimeOfDay(8) : seven }
    #expect(await update(planned(usual: saturday)).alarmWeek == .weekends(.init(8), others: seven))
    let once = AlarmChoices(once: .init(night, .init(6)))
    #expect(await update(planned(choices: once)).alarmWeek == nil)
    let oneDay = { (night: Night) in night.weekday(in: calendar) == 3 ? TimeOfDay(5, 30) : seven }
    let now = await update(planned(usual: oneDay))
    #expect(now.alarmWeek == nil)
    #expect(await phone.ours == 7)
    let rang = await phone.pass(now.now, to: moment(31, 12), in: calendar)
    #expect(rang.contains(moment(30, 5, 30)) && !rang.contains(moment(30, 7)))
  }

  /// The newer of two choices about one morning wins.
  @Test func anEarlyStartAndAChangedMorning() {
    let yes = moment(23, 17)
    let early = PlannedWake.Early(.init(6, 30), agreed: yes)
    func next(_ time: TimeOfDay?, chosen: Date) -> Date? {
      let once = AlarmChoices(once: .init(night, time, chosen: chosen))
      return WakeTimes(planned(early: early, choices: once))?.ring(after: night)
    }
    #expect(WakeTimes(planned(early: early))?.next == moment(24, 6, 30))
    #expect(next(nil, chosen: yes + 60) == nil)
    #expect(next(seven, chosen: yes + 60) == moment(24, 7))
    #expect(next(nil, chosen: yes - 60) == moment(24, 6, 30))
    #expect(next(.init(9), chosen: yes - 60) == moment(24, 6, 30))
    // A yes to an early start never wakes anyone later.
    #expect(next(.init(6), chosen: yes - 60) == moment(24, 6))
    let six = planned(usual: { _ in .init(6) }, early: early)
    #expect(WakeTimes(six)?.next == moment(24, 6))
  }

  /// A change to every morning is about the changed ones too.
  @Test(arguments: [
    PlanCommand.setLine(.alarm, .init(7), ends: nil), .remove(.alarm), .add(.alarm),
  ])
  func aNewUsualTimeEndsWhatWasChosenBeforeIt(_ command: PlanCommand) {
    var own = OwnState()
    own[.alarm] = AlarmChoices(weekend: .init(9), once: .init(night, nil), nap: moment(23, 19))
    let kept = own.keepAlarm(.plan(command), at: moment(23, 18))
    #expect(kept)
    #expect(own[.alarm] == AlarmChoices(nap: moment(23, 19)))
    let others = own.keepAlarm(
      .plan(.setLine(.dimLights, .init(22), ends: nil)), at: moment(23, 18))
    #expect(!others)
  }

  /// Set so that it follows the phone's clock, and only once that can mean no other morning.
  @Test func oneMorningIsSetByTheClockAsSoonAsItCanBe() {
    func one(_ hour: Int) -> Rings? {
      let once = AlarmChoices(once: .init(night, .init(17)))
      let list = WakeTimes(someone(hour, choices: once))?.alarms() ?? []
      return list.first { $0.weekday == 5 }?.rings
    }
    #expect(one(16) == .once(moment(24, 17)))
    #expect(one(18) == .next(.init(17)))
  }
}
