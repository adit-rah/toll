import Foundation
import Promises
import StandIns
import Synchronization
import Testing

@testable import Messages

/// What goes out, how often, and what's never lost.
struct LimitTests {
  @Test func withNoTimerTheLinePromisesNoTime() {
    var snapshot = rich(.init(23, 30))
    let again = snapshot.now.addingTimeInterval(300)
    snapshot.lock = LockStatus(
      .unlocked(.urgent, locksAgain: again), span: snapshot.lock.span, apps: 6, unlocksLeft: 3,
      version: 1, hasNoTimerToLock: true)
    let line = messenger().message(for: snapshot)?.message
    #expect(line?.title.text == "Your apps are unlocked.")
    #expect(line?.detail?.text.hasSuffix("open Appname to lock them again.") == true)
  }

  @Test func filesItCannotUseAreSaidPlainly() {
    var snapshot = rich(.init(18))
    snapshot.lock = LockStatus(
      .broken(.filesUnusable), span: nil, apps: 6, unlocksLeft: 3, version: 1)
    #expect(
      messenger().message(for: snapshot)?.message.title.text == "Appname can’t lock your apps.")
  }

  let person = People.losesTrack
  var calendar: Calendar { person.calendar }
  let night = Night(year: 2026, month: 12, day: 23)
  let friend = StandInFriends.some(1)[0]

  private func moment(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    calendar.date(
      from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))
      ?? .distantPast
  }

  @Test func nothingCountedGoesOutInAQuietWeek() {
    var history = History()
    history.quietUntil = moment(27, 0)
    let planned = messenger(history).notifications(for: rich(.init(18)))
    let early = planned.filter { $0.slot != .uncounted && $0.at < moment(27, 0) }
    #expect(early.map(\.identifier) == [])
    #expect(planned.contains { $0.message.message.id == "lock-reminder" })
  }

  @Test func aBigDayHasASecondAlarmFiveMinutesOn() throws {
    var snapshot = rich(.init(18))
    snapshot.facts[.bigDay] = Fact(night, source: .told, asOf: snapshot.now)
    let alarms = try #require(WakeAlarm.plan(for: snapshot))
    let morning = alarms.filter { calendar.isDate($0.at, inSameDayAs: moment(24, 7)) }
    #expect(morning.map(\.at) == [moment(24, 7), moment(24, 7, 5)])
  }

  @Test func justTheLockKeepsAFriendsNote() async {
    let centre = FakeCentre()
    let asks = messenger()
    let postbox = Postbox(asks, centre: centre)
    let evening = rich(.init(18))
    // Two at once, so the second waits a minute.
    for event in [FriendEvent.goToBed(friend), .turnIn(friend, at: .init(23), mayAccept: true)] {
      if let note = asks.notification(for: event, evening) { _ = await postbox.send(note) }
    }
    #expect(await centre.waitingNow().count == 2)
    await postbox.replan(rich(.init(18), situation: .justTheLock))
    let friends = await centre.waitingNow().filter {
      $0.message.message.topics.contains(.friends) && $0.at > evening.now
    }
    #expect(friends.count == 1)
  }

  @Test func aLockThatCantWorkIsToldOnce() async {
    let centre = FakeCentre()
    let postbox = Postbox(messenger(), centre: centre)
    await postbox.replan(rich(.init(18), state: .broken(.accessOff)))
    let first = await centre.deliver(until: moment(23, 19))
    #expect(first.map(\.message.message.id) == ["cannot-lock"])
    await postbox.replan(rich(.init(20), state: .broken(.accessOff)))
    let again = await centre.waitingNow()
    #expect(!again.contains { $0.message.message.id == "cannot-lock" })
  }

  @Test func cantSleepWaitsAnHourAfterTheLock() {
    let asks = messenger()
    let early = asks.message(for: rich(.init(23, 40)))?.message
    #expect(early?.id == "locked")
    let later = asks.message(for: rich(.init(0, 11)))?.message
    #expect(later?.id == "cant-sleep")
  }

  @Test func everyChangeToTheHistoryIsSaved() async {
    let saved = Mutex<History?>(nil)
    let asks = Messenger(
      appName: name, health: { .clear }, calendar: { People.losesTrack.calendar },
      save: { history in saved.withLock { $0 = history } })
    asks.shown("charge-across", at: moment(24, 18))
    #expect(saved.withLock { $0 } == asks.history)
    await asks.answered("charge-across", .no, at: moment(24, 18))
    #expect(saved.withLock { $0?.kinds["charge-across"]?.noes } == 1)
  }

  @Test func aGiftAtSixInTheMorningWaitsUntilNine() {
    let snapshot = rich(.init(7, 30))
    var early = snapshot
    early.now = moment(24, 7, 30) - 90 * 60
    let planned = messenger().notification(for: .gave(friend, window: "Orbit"), early)
    #expect(planned?.at == moment(24, 9))
  }

  @Test func aGiftIsKeptUntilItHasBeenShown() async throws {
    let centre = FakeCentre()
    let asks = messenger()
    let postbox = Postbox(asks, centre: centre)
    // Notifications are off, then on again.
    await centre.allow(false)
    let gift = try #require(asks.notification(for: .gave(friend, window: "Orbit"), rich(.init(18))))
    _ = await postbox.send(gift)
    await postbox.replan(rich(.init(18)))
    #expect(asks.history.gifts.count == 1)
    await centre.allow(true)
    await postbox.replan(rich(.init(18)))
    let waiting = await centre.waitingNow().filter { $0.slot == .friend }
    #expect(waiting.count == 1)
    await postbox.replan(rich(.init(18)))
    #expect(await centre.waitingNow().filter { $0.slot == .friend }.count == 1)
    #expect(await centre.deliver(until: moment(23, 18)).count(where: { $0.slot == .friend }) == 1)
    await postbox.replan(phone(person, at: moment(24, 13)))
    #expect(asks.history.gifts.isEmpty)
    #expect(!(await centre.waitingNow()).contains { $0.slot == .friend })
  }

  @Test(arguments: [Situation.newBaby, .hardTime])
  func theirFriendsNotesWaitInTheApp(_ situation: Situation) {
    let asks = messenger()
    let evening = rich(.init(18), situation: situation)
    let turnIn = FriendEvent.turnIn(friend, at: .init(23), mayAccept: true)
    for event in [FriendEvent.goToBed(friend), turnIn] {
      #expect(asks.notification(for: event, evening) == nil)
      #expect(asks.note(for: event, evening) != nil)
    }
    #expect(asks.note(for: .goToBed(friend), rich(.init(1), situation: situation)) == nil)
  }

  @Test func aCardLeftUntouchedShowsLess() {
    let asks = messenger()
    for week in 0..<10 {
      asks.shown("charge-across", at: moment(1, 18) + Double(week) * 7 * 86_400)
    }
    asks.shown("ran-later", at: moment(1, 18) + 80 * 86_400)
    #expect(asks.history.kinds["charge-across"]?.ignored == 10)
    #expect(asks.history.stopped == ["charge-across"])
  }

  @Test func theReminderNeverTappedKeepsComing() {
    var history = History()
    for day in 1...30 {
      history.sent.append(
        .init(
          id: "lock-reminder", at: moment(1, 23) + Double(day) * 86_400, slot: .night,
          asks: false, answered: false, settled: false))
    }
    history.settle(at: moment(1, 23) + 32 * 86_400, calendar: calendar)
    #expect(history.quietUntil == nil)
    #expect(history.stopped == [])
  }

  @Test func theHealthQuestionWaitsForSomethingThatNeedsIt() {
    var history = History()
    history.started = Night(year: 2026, month: 11, day: 1)
    let asks = messenger(history, health: .notAsked)
    var nothing = phone(person, at: moment(23, 18))
    nothing.facts[.naps] = nil
    nothing.facts[.drinksCoffeeLate] = nil
    nothing.facts[.firstStartTomorrow] = nil
    #expect(asks.question(for: nothing)?.message.id != "ask-health")
    #expect(asks.question(for: phone(person, at: moment(23, 9)))?.message.id == "ask-health")
  }

  @Test func aLateReminderIsTakenOffTheList() async {
    let centre = FakeCentre()
    let postbox = Postbox(messenger(), centre: centre)
    await postbox.replan(rich(.init(18)))
    _ = await centre.deliver(until: moment(23, 23, 1))
    await postbox.replan(rich(.init(23, 5)))
    #expect(await centre.delivered().count == 1)
    await postbox.replan(rich(.init(23, 20)))
    #expect(await centre.delivered() == [])
  }

  @Test func aClockSetFarAheadDoesNotLeaveYearsOfQuiet() {
    var history = History()
    let ahead = moment(23, 12) + 3 * 365 * 86_400
    history.quietUntil = ahead
    history.questionsQuietUntil = ahead
    history.started = Night(year: 2030, month: 1, day: 1)
    history.record(shown: "charge-across", at: ahead)
    history.record(.no, to: "try-no-coffee", at: ahead, calendar: calendar)
    let now = moment(23, 12)
    history.settle(at: now, calendar: calendar)
    #expect(history.quietUntil == nil)
    #expect(history.questionsQuietUntil == nil)
    #expect(history.started == night)
    let later = now + 61 * 86_400
    #expect(history.allows("charge-across", everyDays: 7, at: later, calendar: calendar))
    #expect(history.allows("try-no-coffee", everyDays: 7, at: later, calendar: calendar))
  }
}

struct AlarmChangeTests {
  let night = Night(year: 2026, month: 12, day: 23)

  private func ahead(_ set: [UUID: Date], _ now: Date) -> [Date] {
    set.values.filter { $0 > now }.sorted()
  }

  /// Planning again at every hour of a week leaves every alarm still ahead where it was.
  @Test(arguments: 0..<24)
  func openingTheAppNeverDropsAnAlarm(_ lockHour: Int) async {
    let calendar = People.losesTrack.calendar
    let lock = TimeOfDay(lockHour, 30)
    let wake = lock.adding(8 * 60)
    let start = night.date(at: .init(12), in: calendar) ?? .distantPast
    let clock = AlarmTests.Clock()
    var before: [Date] = []
    for hour in 0..<72 {
      let now = start + Double(hour) * 3600
      var snapshot = phone(People.losesTrack, at: now, lock: lock, wake: wake)
      snapshot.tonight = nil
      #expect(await WakeAlarm.update(clock, for: snapshot))
      let set = await clock.set
      let missing = before.filter { $0 > now && !set.values.contains($0) }
      #expect(missing == [], "lock at \(lockHour):30, \(hour) hours in")
      before = ahead(set, now)
      #expect(before.count >= 7)
    }
  }

  @Test func alarmsMoveWithThemAcrossTimeZones() async {
    let clock = AlarmTests.Clock()
    var there = People.losesTrack
    await WakeAlarm.update(clock, for: rich(.init(18)))
    there.timeZone = "Europe/London"
    let snapshot = rich(.init(18), person: there)
    await WakeAlarm.update(clock, for: snapshot)
    let times = ahead(await clock.set, snapshot.now)
    #expect(times.count == 8)
    #expect(times.allSatisfy { there.calendar.component(.hour, from: $0) == 7 })
  }

  actor Refusing: AlarmClock {
    var set: [UUID] = []
    var refuses = false
    func waiting() -> [UUID] { set }
    func schedule(_ alarm: WakeAlarm) -> Bool {
      if !refuses { set.append(alarm.id) }
      return !refuses
    }
    func cancel(_ id: UUID) { set.removeAll { $0 == id } }
    func refuse() { refuses = true }
  }

  @Test func aRefusedNewTimeKeepsTheOldAlarm() async {
    let clock = Refusing()
    await WakeAlarm.update(clock, for: rich(.init(18)))
    let old = await clock.set
    await clock.refuse()
    let moved = rich(.init(18), wake: .init(6, 30))
    #expect(await WakeAlarm.update(clock, for: moved) == false)
    #expect(Set(await clock.set) == Set(old))
  }
}
