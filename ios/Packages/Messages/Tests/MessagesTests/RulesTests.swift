import Foundation
import Promises
import StandIns
import Testing

@testable import Messages

struct RulesTests {
  let person = People.losesTrack
  var calendar: Calendar { person.calendar }
  let night = Night(year: 2026, month: 12, day: 23)

  private func reminders(_ planned: [Planned]) -> [Planned] {
    planned.filter { $0.message.message.id == "lock-reminder" }
  }

  private func history(started: Bool = true) -> History {
    var history = History()
    if started { history.started = Night(year: 2026, month: 11, day: 1) }
    return history
  }

  @Test func theReminderComesTenMinutesBeforeAndMakesNoSound() throws {
    let first = try #require(reminders(messenger().notifications(for: rich(.init(18)))).first)
    #expect(first.at == night.date(at: .init(23), in: calendar))
    #expect(!first.sound)
  }

  @Test(arguments: [Night(year: 2027, month: 3, day: 13), Night(year: 2026, month: 10, day: 31)])
  func aHalfPastTwoLockKeepsItsReminderThroughBothClockChanges(_ night: Night) {
    let snapshot = phone(
      person, at: night.date(at: .init(18), in: calendar) ?? .distantPast, lock: .init(2, 30),
      wake: .init(10))
    let planned = reminders(messenger().notifications(for: snapshot))
    #expect(planned.count >= 7)
    for (one, next) in zip(planned, planned.dropFirst()) {
      #expect(next.at.timeIntervalSince(one.at) > 20 * 3600)
    }
    #expect(planned.allSatisfy { !$0.sound })
  }

  @Test func someoneWhoSleepsByDayIsRemindedBeforeTheirOwnLock() throws {
    let snapshot = phone(
      person, at: night.date(at: .init(18), in: calendar) ?? .distantPast, lock: .init(8, 30),
      wake: .init(16))
    let first = try #require(reminders(messenger().notifications(for: snapshot)).first)
    #expect(calendar.component(.hour, from: first.at) == 8)
    #expect(calendar.component(.minute, from: first.at) == 20)
  }

  @Test func aHealthAnswerCancelsWhatWasScheduledAndLeavesOthersAlone() async {
    let centre = FakeCentre()
    let postbox = Postbox(messenger(), centre: centre)
    await postbox.replan(rich(.init(18)))
    #expect(!(reminders(await centre.waitingNow())).isEmpty)
    await postbox.replan(rich(.init(18), situation: .newBaby))
    #expect(reminders(await centre.waitingNow()).isEmpty)
    #expect(await centre.pending().contains("someone-else.1"))
  }

  @Test func withoutPermissionNothingIsSent() async {
    let centre = FakeCentre()
    await centre.forbid()
    let postbox = Postbox(messenger(), centre: centre)
    await postbox.replan(rich(.init(18)))
    #expect(await centre.waitingNow().isEmpty)
    let message = messenger().message(for: rich(.init(18)))
    if let message {
      #expect(await postbox.send(message, at: .distantFuture, sound: true) == .notAllowed)
    }
  }

  @Test func withNothingKnownItStillGivesTheLockTimeAndAsksNothing() {
    var snapshot = rich(.init(18))
    snapshot.plan = nil
    snapshot.tonight = nil
    snapshot.facts = Facts()
    snapshot.nights = []
    let quiet = messenger(history())
    #expect(quiet.message(for: snapshot)?.message.title.text == "Apps lock at 11:10 pm")
    #expect(quiet.question(for: snapshot) == nil)
    #expect(quiet.card(for: snapshot) == nil)
    #expect(WakeAlarm.plan(for: snapshot) == nil)
  }

  @Test func oneCardOrQuestionADayAndTheCardStaysAllDay() throws {
    let quiet = messenger(history())
    var snapshot = rich(.init(8))
    snapshot.plan = Plan(
      lines: snapshot.plan?.lines.filter { $0.kind == .lastCoffee } ?? [],
      from: .sleep(nights: 28))
    let first = try #require(quiet.question(for: snapshot) ?? quiet.card(for: snapshot))
    quiet.shown(first.message.id, at: snapshot.now)
    let later = rich(.init(8, 20))
    let second = quiet.question(for: later) ?? quiet.card(for: later)
    #expect(second == nil || second?.message.id == first.message.id)
  }

  @Test func questionsStopForAMonthAfterThreeSkipsInARow() async {
    let asks = messenger(history())
    let snapshot = rich(.init(12), Night(year: 2026, month: 12, day: 23), person: person)
    for id in ["ask-coffee", "ask-wakes", "ask-outside"] {
      await asks.answered(id, .notNow, at: snapshot.now)
    }
    #expect(asks.history.questionsQuietUntil ?? .distantPast > snapshot.now + 29 * 86_400)
  }

  @Test func theFirstNightAsksNothing() {
    var new = History()
    new.started = night
    #expect(messenger(new).question(for: rich(.init(18))) == nil)
    #expect(messenger(new).question(for: rich(.init(8))) == nil)
    #expect(messenger(new).question(for: rich(.init(13))) == nil)
    let dayTwo = rich(.init(13), Night(year: 2026, month: 12, day: 24))
    #expect(messenger(new).question(for: dayTwo)?.message.id == "ask-outside")
  }

  @Test func ignoredFiveTimesIsHalfAsOftenAndTenTimesStops() {
    var history = History()
    let now = Date(timeIntervalSince1970: 1_798_000_000)
    history.record(shown: "x", at: now)
    for _ in 0..<5 { history.record(.ignored, to: "x", at: now, calendar: calendar) }
    let later = { (days: Double) in now + days * 86_400 }
    #expect(!history.allows("x", everyDays: 7, at: later(8), calendar: calendar))
    #expect(history.allows("x", everyDays: 7, at: later(15), calendar: calendar))
    for _ in 0..<5 { history.record(.ignored, to: "x", at: now, calendar: calendar) }
    #expect(!history.allows("x", everyDays: 7, at: later(400), calendar: calendar))
    #expect(history.stopped == ["x"])
  }

  @Test func aNoTakesItAwayForTwoMonthsAndTwoForGood() {
    var history = History()
    let now = Date(timeIntervalSince1970: 1_798_000_000)
    history.record(.no, to: "x", at: now, calendar: calendar)
    #expect(!history.allows("x", everyDays: nil, at: now + 59 * 86_400, calendar: calendar))
    #expect(history.allows("x", everyDays: nil, at: now + 61 * 86_400, calendar: calendar))
    history.record(.no, to: "x", at: now, calendar: calendar)
    #expect(!history.allows("x", everyDays: nil, at: now + 400 * 86_400, calendar: calendar))
  }

  @Test func threeUnansweredBringAQuietWeek() {
    var history = History()
    let start = Date(timeIntervalSince1970: 1_798_000_000)
    for day in 0..<3 {
      history.sent.append(
        .init(
          id: "weekly-review", at: start + Double(day) * 86_400, slot: .day, asks: true,
          answered: false, settled: false))
      history.settle(at: start + Double(day + 1) * 86_400 + 1, calendar: calendar)
    }
    #expect(history.quietUntil != nil)
  }

  @Test func aDamagedPartOfTheHistoryStartsEmptyAndKeepsTheRest() throws {
    let data = Data(#"{"skipsInARow":2,"kinds":"what","off":["cards","unknown"]}"#.utf8)
    let history = try JSONDecoder().decode(History.self, from: data)
    #expect(history.skipsInARow == 2)
    #expect(history.kinds.isEmpty)
    // What was stopped can't be told, so every switch is off.
    #expect(history.off == Set(Recipe.OffSwitch.allCases).subtracting([.onlyiPhone]))
  }
}

struct AlarmTests {
  actor Clock: AlarmClock {
    var set: [UUID: Date] = [:]
    var others = UUID()
    func waiting() -> [UUID] { Array(set.keys) + [others] }
    func schedule(_ alarm: WakeAlarm) -> Bool {
      set[alarm.id] = alarm.at
      return true
    }
    func cancel(_ id: UUID) { set[id] = nil }
  }

  @Test func aWeekOfMorningsSetTwiceIsStillAWeek() async throws {
    let alarms = try #require(WakeAlarm.plan(for: rich(.init(18))))
    #expect(alarms.count == 8)
    let clock = Clock()
    #expect(await WakeAlarm.set(alarms, on: clock))
    #expect(await WakeAlarm.set(alarms, on: clock))
    #expect(await clock.set.count == 8)
    #expect(await WakeAlarm.set([], on: clock))
    #expect(await clock.set.isEmpty)
  }

  @Test func someoneWhoSleepsByDayWakesThatAfternoon() throws {
    let calendar = People.losesTrack.calendar
    let night = Night(year: 2026, month: 12, day: 23)
    let snapshot = phone(
      People.losesTrack, at: night.date(at: .init(18), in: calendar) ?? .distantPast,
      lock: .init(8, 30), wake: .init(16))
    let alarms = try #require(WakeAlarm.plan(for: snapshot))
    for alarm in alarms {
      #expect(calendar.component(.hour, from: alarm.at) == 16)
      #expect(alarm.at > snapshot.now)
    }
    let gaps = zip(alarms, alarms.dropFirst()).map { $1.at.timeIntervalSince($0.at) }
    #expect(gaps.allSatisfy { $0 == 86_400 })
  }

  @Test func aSkippedNightKeepsItsAlarm() throws {
    let usual = try #require(WakeAlarm.plan(for: rich(.init(18))))
    let skipped = try #require(WakeAlarm.plan(for: rich(.init(18), state: .skipped)))
    #expect(usual.map(\.at) == skipped.map(\.at))
  }
}
