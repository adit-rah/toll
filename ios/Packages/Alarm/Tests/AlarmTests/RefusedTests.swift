import Foundation
import Promises
import StandIns
import Testing
import Words

@testable import Alarm

/// When iPhone won't ring, no page says it will.
struct RefusedTests {
  let phone = FakePhone()
  let calendar = People.losesTrack.calendar

  private func update(_ now: Snapshot) async -> Snapshot {
    now.knowing(await Alarms(phone).update(for: now))
  }

  @Test func beforeIPhoneIsAskedNothingIsOn() async {
    var now = someone(18)
    #expect(now.nextAlarm == .setYourOwn(moment(24, 7), .notSet))
    now.allowed = [:]
    #expect(now.nextAlarm == .setYourOwn(moment(24, 7), .notAsked))
    await phone.allow(nil)
    now = await update(now)
    #expect(now.nextAlarm == .setYourOwn(moment(24, 7), .notAsked))
    #expect(await phone.ours == 0)
  }

  @Test func turnedOffInSettingsItSaysSoBeforeAndAfterReadingAgain() async {
    var now = await update(someone(18))
    now.allowed[.alarms] = false
    #expect(now.nextAlarm == .setYourOwn(moment(24, 7), .notAllowed))
    await phone.allow(false)
    now = await update(someone(18))
    #expect(now.nextAlarm == .setYourOwn(moment(24, 7), .notAllowed))
    // Allowed again, it's on without anyone choosing a time again.
    await phone.allow(true)
    #expect(await update(someone(18)).nextAlarm == .on(moment(24, 7)))
  }

  @Test func alarmsLostInAnUpdateAreSetAgainAndNotTakenForGranted() async {
    _ = await update(someone(18))
    await phone.loseEverything()
    #expect(await update(someone(21)).nextAlarm == .on(moment(24, 7)))
    #expect(await phone.ours == 7)
    await phone.loseEverything()
    await phone.take(0)
    #expect(await update(someone(21)).nextAlarm == .setYourOwn(moment(24, 7), .notSet))
  }

  @Test func aRefusedNewTimeKeepsTheOldAlarmAndSaysToSetOnesOwn() async {
    _ = await update(someone(18))
    await phone.take(0)
    let now = await update(someone(18, wake: .init(6, 30)))
    #expect(now.nextAlarm == .setYourOwn(moment(24, 6, 30), .notSet))
    let rang = await phone.pass(now.now, to: moment(24, 12), in: calendar)
    #expect(rang == [moment(24, 7)])
  }

  /// iPhone doesn't say how many alarms it takes.
  @Test(arguments: 0..<14)
  func whenIPhoneStopsTakingMoreEachMorningIsOnOrTheyAreTold(_ most: Int) async {
    await phone.take(most)
    let friday = Night(year: 2026, month: 12, day: 25)
    var at = moment(25, 20)
    let choices = AlarmChoices(once: .init(friday, .init(9)))
    for _ in 0..<7 {
      let now = await update(snapshot(at, weekend: .init(8), choices: choices))
      let rang = await phone.pass(at, to: at + 86_400, in: calendar)
      switch now.nextAlarm {
      case .on(let ring): #expect(rang == [ring])
      case .setYourOwn: #expect(rang == [])
      default: Issue.record("an alarm is wanted")
      }
      at += 86_400
    }
  }

  @Test func withNoPlanToReadWhatIsSetStaysSetAndIsStillKnown() async {
    #expect(await update(blank()).nextAlarm == .unknown)
    _ = await update(someone(18))
    let now = await update(blank())
    #expect(now.nextAlarm == .on(moment(24, 7)))
    #expect(await phone.ours == 7)
    await phone.allow(false)
    #expect(await update(blank()).nextAlarm == .unknown)
  }

  private func blank() -> Snapshot {
    var now = someone(18)
    now.plan = nil
    return now
  }

  /// Someone who says it's a hard time still has work in the morning.
  @Test(arguments: [LeftOut.Why.situation, .justTheLock, .shortOfSleep, .answerRuledItOut])
  func aPlanThatHidesItsLinesTakesNoAlarmAway(_ why: LeftOut.Why) async {
    _ = await update(someone(18))
    var now = someone(18)
    now.plan = Plan(lines: [], leftOut: [LeftOut(.alarm, why)], from: .typed)
    #expect(await update(now).nextAlarm == .on(moment(24, 7)))
    #expect(await phone.ours == 7)
    now.plan = Plan(lines: [], leftOut: [LeftOut(.alarm, .theyRemovedIt)], from: .typed)
    #expect(await update(now).nextAlarm == .noAlarm)
    #expect(await phone.ours == 0)
  }

  @Test func noAlarmTakesOursAwayAndNobodyElses() async {
    _ = await update(someone(18))
    let now = await update(someone(18, wake: nil))
    #expect(now.nextAlarm == .noAlarm)
    #expect(await phone.ours == 0)
    #expect(await phone.held()?.count == 1)
  }

  @Test func anAlarmThatIsRingingIsNeverTakenAway() async {
    let ringing = SetAlarm(.wake, .weekly(5, .init(7)), weekday: 5)
    actor Ringing: AlarmClock {
      let one: HeldAlarm
      var cancelled = 0
      init(_ one: HeldAlarm) { self.one = one }
      func isAllowed() -> Bool? { true }
      func held() -> [HeldAlarm]? { [one] }
      func set(_ alarm: SetAlarm) -> Bool { true }
      func cancel(_ id: UUID) { cancelled += 1 }
    }
    let clock = Ringing(HeldAlarm(id: ringing.id, rings: ringing.rings, isRinging: true))
    for wake in [TimeOfDay(7), .init(6), nil] {
      _ = await Alarms(clock).update(for: snapshot(moment(24, 7), wake: wake))
    }
    #expect(await clock.cancelled == 0)
  }

  @Test func updatesAtTheSameMomentTakeTurns() async {
    let alarms = Alarms(phone)
    await withTaskGroup(of: Void.self) { group in
      for minute in 0..<20 {
        group.addTask { _ = await alarms.update(for: someone(18, minute, wake: .init(6, minute))) }
      }
    }
    #expect(await phone.ours == 7)
    #expect(await update(someone(19)).nextAlarm == .on(moment(24, 7)))
  }

  @Test func theWordsKeepTheRules() {
    #expect(WordCheck.findings(in: AlarmWords.self) == [])
  }
}
