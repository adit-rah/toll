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

  @Test func justTheLockKeepsAFriendsNote() async {
    let centre = FakeCentre()
    let asks = messenger()
    let postbox = Postbox(asks, centre: centre)
    let evening = rich(.init(18))
    // Two at once, so the second waits a minute.
    for event in [
      FriendEvent.goToBed(friend, mayLock: true), .turnIn(friend, at: .init(23), mayAccept: true),
    ] {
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

  @Test func aDaytimeLockNeverBringsAMessageForTheNight() {
    var day = rich(.init(11))
    let until = day.now.addingTimeInterval(6 * 60 * 60)
    let span = Span(lock: day.now.addingTimeInterval(-2 * 60 * 60), unlock: until)
    day.lock = LockStatus(
      .locked(Locked(since: span.lock)), span: span, apps: 3, unlocksLeft: 3, version: 1,
      daytime: [DaytimeOn(id: UUID(), name: "Study", until: until)])
    #expect(messenger().message(for: day)?.message.id == "locked")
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

  /// Tonight is skipped, so the next lock is tomorrow's. Two at once are moved a minute apart,
  /// which must not carry the second past the hour the apps would have locked.
  @Test func aGiftMovedPastTheLockTimeWaitsForTheDay() async throws {
    let centre = FakeCentre()
    let asks = messenger()
    let postbox = Postbox(asks, centre: centre)
    let late = phone(person, at: moment(24, 23, 9) + 30, state: .skipped)
    for friend in StandInFriends.some(2) {
      let planned = asks.notification(for: .gave(friend, window: "Orbit"), late)
      if let planned { _ = await postbox.send(planned) }
    }
    let at = await centre.waitingNow().map(\.at)
    #expect(at == [moment(24, 23, 9) + 30])
    #expect(asks.history.gifts.filter { $0.at == nil }.count == 1)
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
    for event in [FriendEvent.goToBed(friend, mayLock: true), turnIn] {
      #expect(asks.notification(for: event, evening) == nil)
      #expect(asks.note(for: event, evening) != nil)
    }
    #expect(
      asks.note(for: .goToBed(friend, mayLock: true), rich(.init(1), situation: situation)) == nil)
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
