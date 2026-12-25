import Foundation
import Promises
import SafetyCheck
import StandIns
import Testing

@testable import Messages

private let person = People.losesTrack
private var calendar: Calendar { person.calendar }
private let night = Night(year: 2026, month: 12, day: 23)

private func moment(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
  calendar.date(
    from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))
    ?? .distantPast
}

/// Someone who locks at 8:30 am and is up at 4:00 pm.
private func daySleeper(at now: Date, slept: Int? = 433) -> Snapshot {
  var snapshot = phone(person, at: now, lock: .init(8, 30), wake: .init(16), slept: slept)
  // The alarm is worked out from the usual hours, as with a plan and nothing changed tonight.
  snapshot.tonight = nil
  return snapshot
}

private func passes(_ id: String, _ snapshot: Snapshot) -> Bool {
  let asks = messenger()
  guard let recipe = asks.recipe(for: id) else { return false }
  return asks.approved(recipe, asks.context(snapshot)) != nil
}

struct SituationFaults {
  @Test(arguments: [Situation.troubleSleeping, .healthCaution])
  func noOfferToLockEarlierReachesThem(_ situation: Situation) {
    let lock = moment(23, 22, 40)
    let early = rich(
      .init(18), offer: .earlyStart(Span(lock: lock, unlock: lock + 8 * 3600)),
      situation: situation)
    #expect(!passes("offer-early-start", early), "Lock at 10:40 pm and wake at …?")
    let clocks = rich(.init(18), offer: .clocksChange(lock: lock), situation: situation)
    #expect(!passes("offer-clocks", clocks), "move your lock 15 minutes earlier each night")
  }

  @Test(arguments: [
    Situation.newBaby, .hardTime, .ill, .away, .shifts, .somethingBig, .ramadan,
  ])
  func noNapSuggestionWhileTheirLifeHasChanged(_ situation: Situation) {
    #expect(!passes("nap-before", rich(.init(9), situation: situation)))
  }

  @Test(arguments: [Situation.newBaby, .hardTime])
  func nobodyUpWithABabyOrGrievingIsToldToGoToBed(_ situation: Situation) {
    let planned = messenger().notification(
      for: .goToBed(StandInFriends.some(1)[0]), rich(.init(21), situation: situation))
    #expect(planned == nil, "\(planned?.message.message.detail?.text ?? "")")
  }
}

struct DrivingWarningFaults {
  @Test func someoneWhoSleepsByDayIsWarnedWhenTheyGetUp() {
    let said = messenger().message(for: daySleeper(at: moment(24, 16, 10), slept: 250))
    #expect(said?.message.title == SafetyCheck.drivingWarning, "\(said?.message.title.text ?? "")")
  }

  @Test func awayFromHomeDoesNotHideTheWarning() {
    let said = messenger().message(for: rich(.init(8), state: .away, slept: 250))
    #expect(said?.message.title == SafetyCheck.drivingWarning, "\(said?.message.title.text ?? "")")
  }
}

struct AlarmFaults {
  /// Opening the app, or anything else that plans again, after noon and before the alarm.
  @Test func someoneWhoSleepsByDayKeepsTodaysAlarm() throws {
    let morning = try #require(WakeAlarm.plan(for: daySleeper(at: moment(24, 9))))
    let afternoon = try #require(WakeAlarm.plan(for: daySleeper(at: moment(24, 13))))
    let today = moment(24, 16)
    #expect(morning.contains { $0.at == today })
    #expect(afternoon.contains { $0.at == today }, "today's 4:00 pm alarm is cancelled at noon")
  }
}

struct LimitFaults {
  @Test func aFriendsNoteDoesNotCancelTheLockReminder() async {
    let centre = FakeCentre()
    let postbox = Postbox(messenger(), centre: centre)
    let evening = rich(.init(18))
    await postbox.replan(evening)
    let at = moment(23, 22, 55)
    let asks = messenger()
    let later = phone(person, at: at)
    let note = asks.notification(for: .goToBed(StandInFriends.some(1)[0]), later)
    if let note { _ = await postbox.send(note) }
    await postbox.replan(later)
    let waiting = await centre.waitingNow()
    #expect(
      waiting.contains { $0.message.message.id == "lock-reminder" && $0.at == moment(23, 23) })
  }

  @Test func theQuietWeekCoversTheNextSundaysReview() {
    var history = History()
    let sunday = moment(27, 9)
    // Three in a row unanswered, the last a week before the one being planned.
    for (index, days) in [15.0, 8, 7].enumerated() {
      history.sent.append(
        .init(
          id: index == 0 ? "ask-about" : "weekly-review", at: sunday - days * 86_400,
          slot: .day, asks: true, answered: false, settled: false))
    }
    let asks = messenger(history)
    let planned = asks.notifications(for: phone(person, at: sunday - 5 * 86_400))
    #expect(asks.history.quietUntil != nil)
    #expect(!planned.contains { $0.message.message.id == "weekly-review" && $0.at <= sunday })
  }

  @Test func aPausedPhoneIsNotToldToMakeSureTonightWorks() {
    let planned = messenger().notifications(
      for: rich(.init(18), state: .paused(.chosen, until: nil)))
    #expect(!planned.contains { $0.message.message.id == "not-checked" })
  }

  /// A later version adds a place a notification can count. The older app reads the file again.
  @Test func oneUnreadableLineDoesNotForgetEveryOtherOne() throws {
    let data = Data(
      #"""
      {"sent":[{"id":"a","at":1,"slot":"day","asks":true,"answered":false,"settled":true},
               {"id":"b","at":2,"slot":"noon","asks":true,"answered":false,"settled":true}],
       "kinds":{"x":{"shown":3,"done":0,"ignored":10,"noes":2},"y":{"shown":1}}}
      """#.utf8)
    let history = try JSONDecoder().decode(History.self, from: data)
    #expect(history.sent.contains { $0.id == "a" })
    #expect(history.kinds["x"]?.noes == 2, "two noes are gone")
  }
}

struct FriendFaults {
  /// Unlocks at 10:30 am. The gift arrives in the night.
  @Test func aGiftStillArrivesForSomeoneWhoUnlocksAfterNine() {
    let snapshot = phone(person, at: moment(24, 3), lock: .init(2), wake: .init(10, 30))
    let planned = messenger().notification(
      for: .gave(StandInFriends.some(1)[0], window: "Orbit"), snapshot)
    #expect(planned != nil)
  }

  @Test func aFriendsWindowKeepsTheirHour() {
    var friend = StandInFriends.some(1)[0]
    friend.timeZone = "Asia/Kolkata"
    // 9:00 am in Toronto is 7:30 pm for them.
    let planned = messenger().notification(for: .goToBed(friend), phone(person, at: moment(24, 9)))
    #expect(planned?.message.message.from?.hour == .evening)
  }
}

struct NeverFalseFaults {
  /// Locks at 2:30 am. At 1:00 am the early start is this morning, not tomorrow.
  @Test func anEarlyStartIsNotCalledTomorrowAfterMidnight() {
    let lock = moment(24, 1, 30)
    let snapshot = phone(
      person, at: moment(24, 0, 30), lock: .init(2, 30), wake: .init(10),
      offer: .earlyStart(Span(lock: lock, unlock: moment(24, 9))))
    let asks = messenger()
    let said = asks.question(for: snapshot)?.message
    #expect(said?.detail?.text.contains("tomorrow") != true, "\(said?.detail?.text ?? "")")
  }
}
