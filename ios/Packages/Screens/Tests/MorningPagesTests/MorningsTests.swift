import Alarm
import Foundation
import Pages
import Promises
import ScreenCheck
import StandIns
import Testing
import Words

@testable import MorningPages

let wednesday = Night(year: 2026, month: 12, day: 23)
let friday = Night(year: 2026, month: 12, day: 25)

/// The person in the pictures, with an alarm in the plan if one is given.
func at(
  _ hour: Int, _ minute: Int = 0, on night: Night = wednesday, alarm: TimeOfDay? = nil,
  weekend: TimeOfDay? = nil, person: Person = People.losesTrack, state: LockState? = nil,
  allowed: Bool? = true, holds: Bool = true
) -> Snapshot {
  var now = Snapshot.standIn(
    person, at: TimeOfDay(hour, minute), night: night, state: state,
    allowed: allowed.map { [.alarms: $0] } ?? [:])
  if let alarm {
    let line = PlanLine(.alarm, at: alarm, reason: .theyChose)
    now.plan = Plan(lines: (now.plan?.lines ?? []) + [line], from: .typed)
  }
  now.own[.alarm] = AlarmChoices(weekend: weekend)
  if holds, let times = WakeTimes(now) {
    let rings = (-1..<8).compactMap { times.ring(after: now.night.adding($0, in: now.calendar)) }
    now.facts[.alarmsHeld] = Fact(.init(rings: rings), source: .told, asOf: now.now)
  }
  return now
}

func read(_ id: PageID, _ now: Snapshot, _ state: Mornings.State? = nil) -> [String] {
  Mornings.page(id, state ?? Mornings.start(id, now), now).read
}

struct MorningsTests {
  @Test func yourMorningsReadsAsDrawn() throws {
    var now = at(9)
    now.facts[.awakeWeekend] = Fact(TimeOfDay(9, 10), source: .told, asOf: now.now)
    now.facts[.recentWakeUps] = Fact(
      (1...14).reversed().map { offset in
        let night = now.night.adding(-offset, in: now.calendar)
        let weekend = night.isWeekend(in: now.calendar)
        return WakeUp(night, weekend ? TimeOfDay(9, 5 + offset) : TimeOfDay(6, 50 + offset))
      }, source: .measured(nights: 14), asOf: now.now)
    let page = Mornings.page(.yourMornings, .init(), now)
    #expect(
      page.read == [
        "You wake up about 2 hours later on weekends.",
        "That’s common. If you’re short of sleep in the week, sleeping in can help.",
        "Choose a wake-up time", "Keep it like this",
      ])
    guard case .chart(let chart) = try #require(page.parts.first) else {
      Issue.record("no chart")
      return
    }
    #expect(chart.lines.map(\.label.text) == ["7\u{a0}am", "8\u{a0}am", "9\u{a0}am"])
    #expect(chart.marks.count == 14)
    #expect(chart.marks.filter(\.second).count == 4)
    #expect(chart.series.map(\.name.text) == ["Weekdays", "Weekends"])
  }

  /// Steps alone, hidden times, or weekends that aren't later: it asks, and claims nothing.
  @Test func withNothingKnownAboutWeekendsItOnlyAsks() {
    #expect(read(.yourMornings, at(9)).first == "When would you like to wake up?")
    var now = at(9)
    now.facts[.awakeWeekend] = Fact(TimeOfDay(7, 40), source: .told, asOf: now.now)
    #expect(read(.yourMornings, now).first == "When would you like to wake up?")
  }

  @Test func choosingATimeReadsAsDrawn() {
    #expect(
      read(.alarmTime, at(9)) == [
        "When would you like to wake up?", "7:00 am every day",
        "7:00 am, or 8:00 am on weekends | An extra hour", "No alarm", "Another time",
      ])
  }

  @Test func fridayEveningReadsAsDrawn() {
    let now = at(18, on: friday, alarm: .init(7), weekend: .init(8))
    #expect(
      read(.saturday, now) == [
        "What time tomorrow?", "Tomorrow is Saturday, so your alarm can wait.",
        "8:00 am | Your usual weekend time", "7:00 am | Same as today", "No alarm",
      ])
    // Opened on another day, nothing says tomorrow is Saturday.
    #expect(read(.saturday, at(18, alarm: .init(7)))[0] == "When would you like to wake up?")
  }

  @Test func whatTheyChooseIsSent() {
    let now = at(9)
    func steps(_ choice: String, _ state: Mornings.State = .init()) -> [PageStep] {
      var state = state
      return Mornings.tap(.choose("wake", choice), on: .alarmTime, &state, now)
    }
    func weekends(_ time: TimeOfDay?) -> PageStep {
      .send(AlarmCommand.weekends(time).sent ?? .open(.tonight))
    }
    let seven = PageStep.send(.plan(.setLine(.alarm, .init(7), ends: nil)))
    #expect(steps("same") == [seven, weekends(nil), .go(.alarmSet)])
    #expect(steps("hour") == [seven, weekends(.init(8)), .go(.alarmSet)])
    #expect(steps("none") == [.send(.plan(.remove(.alarm))), weekends(nil), .close])
    var state = Mornings.State()
    #expect(Mornings.tap(.tap("other"), on: .alarmTime, &state, now) == [.go(.anotherTime)])
  }

  @Test func anotherTimeComesBackAsChoices() {
    let now = at(9)
    var state = Mornings.State()
    #expect(read(.anotherTime, now) == ["When would you like to wake up?", "Continue"])
    _ = Mornings.tap(.time("wake", .init(6, 20)), on: .anotherTime, &state, now)
    #expect(Mornings.tap(.tap("use"), on: .anotherTime, &state, now) == [.back])
    #expect(read(.alarmTime, now, state)[1] == "6:20 am every day")
    #expect(
      Mornings.tap(.choose("wake", "same"), on: .alarmTime, &state, now).first
        == .send(.plan(.setLine(.alarm, .init(6, 20), ends: nil))))
  }

  @Test func iPhoneIsAskedAtTheFirstAlarmAndANoKeepsTheirChoice() {
    let now = at(9, allowed: nil)
    for answer in [true, false] {
      var state = Mornings.State()
      let asked = Mornings.tap(.choose("wake", "same"), on: .alarmTime, &state, now)
      #expect(asked == [.ask(.alarms)])
      let then = Mornings.tap(.answered(.alarms, answer), on: .alarmTime, &state, now)
      #expect(then.first == .send(.plan(.setLine(.alarm, .init(7), ends: nil))))
      #expect(then.last == .go(.alarmSet))
      #expect(state.waiting == nil)
    }
  }

  @Test func thePlansOfferIsAnsweredByWhatTheyChoose() {
    let offer = PlanOffer(
      id: UUID(), change: .steadyMornings(wake: .init(6, 30), weekendWake: .init(7, 30)),
      ends: .distantFuture)
    var now = at(9, alarm: .init(7))
    now.offer = offer
    #expect(read(.alarmTime, now)[2] == "6:30 am, or 7:30 am on weekends | An extra hour")
    for (choice, yes) in [("hour", true), ("same", false), ("none", false)] {
      var state = Mornings.start(.alarmTime, now)
      let steps = Mornings.tap(.choose("wake", choice), on: .alarmTime, &state, now)
      #expect(steps.contains(.send(.plan(.answer(offer.id, yes: yes)))))
    }
    var state = Mornings.start(.yourMornings, now)
    #expect(
      Mornings.tap(.tap("keep"), on: .yourMornings, &state, now)
        == [.send(.plan(.answer(offer.id, yes: false))), .close])
  }

  @Test func theSameEveryDayStillHasALaterSaturdayToChoose() {
    let now = at(18, 20, on: friday, alarm: .init(7))
    #expect(
      read(.saturday, now).suffix(3) == [
        "8:00 am | An extra hour", "7:00 am | Your usual weekend time", "No alarm",
      ])
    var state = Mornings.State()
    var own = OwnState()
    let steps = Mornings.tap(.choose("saturday", "hour"), on: .saturday, &state, now)
    for case .send(let command) in steps { _ = own.keepAlarm(command, at: now.now) }
    #expect(own[.alarm]?.once == .init(friday, .init(8), chosen: now.now))
    #expect(steps.last == .go(.alarmSet))
  }

  /// Set for a moment, a day or more ahead, it stays behind when they fly.
  @Test func aSaturdayMoreThanADayAheadSaysToOpenTheAppAfterAFlight() {
    func note(_ now: Snapshot) -> Bool {
      var (now, state) = (now, Mornings.State())
      _ = Mornings.tap(.choose("saturday", "hour"), on: .saturday, &state, now)
      now.own[.alarm] = AlarmChoices(once: .init(friday, .init(8), chosen: now.now))
      let times = WakeTimes(now)
      let ring = times?.ring(after: friday)
      now.facts[.alarmsHeld] = Fact(
        .init(rings: [ring].compactMap { $0 }), source: .told, asOf: now.now)
      return read(.alarmSet, now, state).contains { $0.hasPrefix("If you change time zones") }
    }
    let thursday = friday.adding(-1, in: People.losesTrack.calendar)
    var early = at(23, on: thursday, alarm: .init(7), holds: false)
    early.now = thursday.date(at: .init(7, 30), in: early.calendar) ?? early.now
    #expect(note(early))
    #expect(!note(at(18, on: friday, alarm: .init(7), holds: false)))
  }

  @Test func oneSaturdayIsChangedAndNoOther() {
    let now = at(18, on: friday, alarm: .init(7), weekend: .init(8))
    for (choice, time) in [("usual", TimeOfDay(8)), ("today", .init(7)), ("none", nil)] {
      var state = Mornings.State()
      let steps = Mornings.tap(.choose("saturday", choice), on: .saturday, &state, now)
      var own = OwnState()
      for case .send(let command) in steps { _ = own.keepAlarm(command, at: now.now) }
      #expect(own[.alarm]?.once == .init(friday, time, chosen: now.now))
      #expect(steps.contains(.send(.answer(message: "ask-saturday", .yes))))
    }
    // On Friday morning, the night ahead is still the one that ends on Saturday.
    var state = Mornings.State()
    let morning = at(9, on: friday.adding(-1, in: now.calendar), alarm: .init(7))
    let steps = Mornings.tap(.choose("saturday", "none"), on: .saturday, &state, morning)
    #expect(steps.first == .send(AlarmCommand.once(friday, nil).sent ?? .open(.tonight)))
  }

  @Test func theWordsKeepTheRules() {
    #expect(WordCheck.findings(in: MorningWords.self) == [])
  }

  @Test func nothingIsWrongOnAnyPage() {
    let robot = Robot(Mornings.self)
    #expect(robot.faults.sorted() == [])
    #expect(robot.opens == [])
  }
}
