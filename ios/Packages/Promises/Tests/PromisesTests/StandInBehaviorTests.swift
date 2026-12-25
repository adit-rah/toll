import Foundation
import StandIns
import Testing

@testable import Promises

/// The stand-ins are what other parts are built against, so they keep the promises they stand for.
struct StandInBehaviorTests {
  let person = People.losesTrack

  func at(_ person: Person, _ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 12) throws
    -> Date
  {
    try #require(
      person.calendar.date(
        from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute)))
  }

  @Test func anUnlockLocksAgain() async throws {
    let lock = StandInLock(person)
    let night = try at(person, 24, 1)
    _ = await lock.send(.unlock(.urgent), at: night)
    #expect(lock.status(at: night.addingTimeInterval(301)).isLocked)
  }

  @Test func aLockByHandEndsAtItsUnlockTime() async throws {
    let lock = StandInLock(person)
    _ = await lock.send(.lockNow(from: .app), at: try at(person, 23, 22))
    #expect(!lock.status(at: try at(person, 24, 15)).isLocked)
  }

  @Test func aSkipIsForOneNight() async throws {
    let lock = StandInLock(person)
    _ = await lock.send(.skipTonight, at: try at(person, 23, 20))
    #expect(lock.status(at: try at(person, 25, 2)).state != .skipped)
  }

  @Test func aPauseEnds() async throws {
    let lock = StandInLock(person)
    let until = try at(person, 24, 12)
    _ = await lock.send(.pause(.chosen, until: until), at: try at(person, 23, 20))
    #expect(lock.status(at: try at(person, 26, 2)).isLocked)
  }

  @Test func undoStopsAfterItsTime() async throws {
    let lock = StandInLock(person)
    let tap = try at(person, 23, 20)
    _ = await lock.send(.lockNow(from: .app), at: tap)
    let answer = await lock.send(.undo(from: .app), at: tap.addingTimeInterval(3600))
    #expect(answer.status.isLocked)
  }

  @Test func lockNowInTheMorningIsRefused() async throws {
    let lock = StandInLock(person)
    let answer = await lock.send(.lockNow(from: .app), at: try at(person, 24, 8))
    #expect(!answer.status.isLocked)
    if let span = answer.status.span { #expect(span.unlock > span.lock) }
  }

  @Test func aLockThatStartedIsNotMoved() async throws {
    let lock = StandInLock(person)
    let night = try at(person, 24, 1)
    _ = await lock.send(.lockLater(night.addingTimeInterval(3600)), at: night)
    #expect(lock.status(at: night).isLocked)
  }

  /// Sleeps 9 am to 4 pm, so their night is still on after noon.
  @Test func aDaySleeperStaysLockedPastNoon() throws {
    let person = People.shiftWorker
    let lock = StandInLock(person)
    #expect(lock.status(at: try at(person, 24, 11)).isLocked)
    #expect(lock.status(at: try at(person, 24, 13)).isLocked)
  }

  @Test func aDaySleeperUnlocksOnTheClockWhenTheClocksChange() throws {
    let person = People.shiftWorker
    let lock = StandInLock(person)
    let span = try #require(lock.status(at: try at(person, 7, 20, month: 3)).span)
    #expect(person.calendar.component(.hour, from: span.unlock) == 16)
  }

  @Test func aPauseDuringALockStartsInTheMorning() async throws {
    let lock = StandInLock(person)
    let night = try at(person, 24, 1)
    let answer = await lock.send(.pause(.ill, until: nil), at: night)
    #expect(answer.status.isLocked && answer.status.waiting == .pause(.ill, until: nil))
    #expect(lock.status(at: try at(person, 24, 9)).state == .paused(.ill, until: nil))
  }

  @Test func newTimesDuringALockStartTomorrow() async throws {
    let lock = StandInLock(person)
    let hours = UsualHours(every: .init(lock: .init(22), unlock: .init(6)))
    _ = await lock.send(.setUsual(hours), at: try at(person, 24, 1))
    #expect(lock.status(at: try at(person, 24, 6, 30)).isLocked)
    #expect(lock.status(at: try at(person, 24, 22, 5)).isLocked)
  }

  @Test func turningInTogetherIsNeverLater() async throws {
    let lock = StandInLock(person)
    let friend = UUID()
    let evening = try at(person, 23, 20)
    let own = try #require(lock.status(at: evening).span?.lock)
    _ = await lock.send(.turnIn(own.addingTimeInterval(1200), with: friend), at: evening)
    #expect(lock.status(at: evening).span?.lock == own)
    _ = await lock.send(.turnIn(own.addingTimeInterval(-1200), with: friend), at: evening)
    #expect(lock.status(at: evening).tonight == .turnIn(with: friend))
  }

  @Test func laterIsTwoHoursAtMost() async throws {
    let lock = StandInLock(person)
    let evening = try at(person, 23, 20)
    let own = try #require(lock.status(at: evening).span?.lock)
    let last = await lock.send(.lockLater(own.addingTimeInterval(7200)), at: evening)
    #expect(last == .done(lock.status(at: evening)) && last.status.tonight == .later)
    let answer = await lock.send(.lockLater(own.addingTimeInterval(7260)), at: evening)
    #expect(answer == .refused(.tooMuchLater, lock.status(at: evening)))
  }

  @Test func threeFiveMinutesAWeekAndUrgentAlways() async throws {
    let lock = StandInLock(person)
    let night = try at(person, 24, 1)
    for n in 0..<3 {
      let asked = night.addingTimeInterval(Double(n) * 600)
      let answer = await lock.send(.unlock(.fiveMinutes), at: asked)
      #expect(answer.status.state == .waiting(opens: asked.addingTimeInterval(60)))
      #expect(!lock.status(at: asked.addingTimeInterval(61)).isLocked)
      #expect(lock.status(at: asked.addingTimeInterval(361)).isLocked)
    }
    let after = night.addingTimeInterval(1800)
    guard case .refused(.noUnlocksLeft, _) = await lock.send(.unlock(.fiveMinutes), at: after)
    else {
      Issue.record("a fourth was allowed")
      return
    }
    #expect(await lock.send(.unlock(.urgent), at: after).status.isLocked == false)
  }

  @Test(arguments: [UnlockKind.fiveMinutes, .urgent])
  func urgentWhileOpenStartsAgain(first: UnlockKind) async throws {
    let lock = StandInLock(person)
    let night = try at(person, 24, 1)
    _ = await lock.send(.unlock(first), at: night)
    let tap = night + (first == .urgent ? 270 : 330)
    let left = lock.status(at: tap).unlocksLeft
    let after = await lock.send(.unlock(.urgent), at: tap).status
    #expect(after.state == .unlocked(.urgent, locksAgain: tap + 300) && after.unlocksLeft == left)
    #expect(lock.status(at: tap + 300).isLocked)
  }

  /// Any commands at any times: a lock is never past its unlock time, and an unlock always ends.
  @Test(arguments: People.all.map(\.id))
  func anythingInAnyOrder(id: String) async throws {
    let person = try #require(People.all.first { $0.id == id })
    let lock = StandInLock(person)
    var dice = Dice(seed: 7)
    var now = try at(person, 1, 12, month: 10)
    for _ in 0..<2000 {
      now += Double(Int.random(in: 1...240, using: &dice)) * 60
      let commands: [LockCommand] = [
        .lockNow(from: .app), .undo(from: .app), .lockLater(now + 1800),
        .turnIn(now + 900, with: UUID()),
        .skipTonight, .useUsualTonight, .unlock(.urgent), .unlock(.fiveMinutes), .keepLocked,
        .lockAgain, .imUp, .pause(.chosen, until: now + 86_400), .resume,
      ]
      let status = await lock.send(
        commands[Int.random(in: 0..<commands.count, using: &dice)], at: now
      )
      .status
      if status.isLocked { #expect(try #require(status.span).contains(now)) }
      if let span = status.span { #expect(span.minutes <= 14 * 60) }
      if case .unlocked(_, let again) = status.state { #expect(again > now && again <= now + 300) }
    }
  }

  /// Once apps are locked, only "I'm up" or deleting everything ends it before the time it says.
  /// Everything else, a pause or new times included, waits for the morning.
  @Test(arguments: People.all.map(\.id), [1, 4])
  func aLockIsNeverCutShort(id: String, seed: Int) async throws {
    var person = try #require(People.all.first { $0.id == id })
    if seed % 2 == 1 { person.timeZone = "Asia/Kathmandu" }
    let lock = StandInLock(person)
    var dice = Dice(seed: UInt64(seed))
    var now = try at(person, 1, 12, month: 10)
    var promised: Date?
    var log: [String] = []
    for _ in 0..<3000 {
      now += Double(Int.random(in: 1...300, using: &dice)) * 60
      let status = lock.status(at: now)
      if let promised, now < promised {
        let held: Bool
        switch status.state {
        case .locked, .waiting, .unlocked: held = true
        default: held = false
        }
        guard held, status.span?.unlock == promised else {
          Issue.record(
            "\(id) \(seed): said \(promised), at \(now) \(status)\n\(log.suffix(8).joined(separator: "\n"))"
          )
          return
        }
      }
      let hours = UsualHours(
        every: .init(
          lock: .init(minutes: 21 * 60 + 10 * Int.random(in: 0..<36, using: &dice)),
          unlock: .init(minutes: 6 * 60 + 10 * Int.random(in: 0..<24, using: &dice))))
      let shown = status.span ?? Span(lock: now + 3600, unlock: now + 9 * 3600)
      let commands: [LockCommand] = [
        .lockNow(from: .app), .undo(from: .app), .lockLater(shown.lock + 1800),
        .turnIn(shown.lock - 900, with: UUID()),
        .tonight(Span(lock: shown.lock - 900, unlock: shown.unlock - 1800)),
        .skipTonight, .useUsualTonight, .unlock(.urgent), .unlock(.fiveMinutes), .lockAgain,
        .pause(.chosen, until: now + 172_800), .resume, .setUsual(hours),
      ]
      let command = commands[Int.random(in: 0..<commands.count, using: &dice)]
      let after = await lock.send(command, at: now).status
      log.append("\(now) \(command) -> \(after.state) \(String(describing: after.span))")
      // The 10 seconds to undo a lock by hand are the one way back.
      if case .locked(let on) = after.state, on.undoUntil == nil {
        promised = after.span?.unlock
      } else if let was = promised, was <= now || !after.isLocked {
        promised = was > now ? promised : nil
      }
    }
  }

  @Test func newTimesSavedDuringALockStartAfterIt() async throws {
    let lock = StandInLock(person)
    let now = try at(person, 6, 23, 50, month: 10)
    let on = try #require(lock.status(at: now).span)
    let morning = UsualHours(every: .init(lock: .init(9, 10), unlock: .init(17, 50)))
    let answer = await lock.send(.setUsual(morning), at: now)
    guard case .fromMorning(let status) = answer else {
      Issue.record("\(answer)")
      return
    }
    #expect(status.isLocked && status.span == on)
    #expect(lock.status(at: on.unlock - 1).span == on)
    _ = await lock.send(.resume, at: on.unlock + 60)
    let after = lock.status(at: on.unlock + 60)
    #expect(!after.isLocked && after.span?.lock != on.lock)
  }

  /// A lock set by hand while paused, then the pause lifted: the lock the pause had hidden comes
  /// back and doesn't take over, then or after another pause.
  @Test func liftingAPauseDoesNotChangeALockSetByHand() async throws {
    let lock = StandInLock(person)
    // Monday's night locks from 10 am to 9:30 pm on the Tuesday, Tuesday's from 10 pm to midnight.
    var hours = UsualHours(every: .init(lock: .init(22), unlock: .init(0)))
    hours.byWeekday[2] = .init(lock: .init(10), unlock: .init(21, 30))
    _ = await lock.send(.setUsual(hours), at: try at(person, 5, 8, month: 10))
    _ = await lock.send(.pause(.away, until: nil), at: try at(person, 6, 8, month: 10))
    let now = try at(person, 6, 20, 50, month: 10)
    let said = await lock.send(.lockNow(from: .app), at: now).status
    #expect(said.isLocked && said.span?.lock == now)
    for (command, later) in [(LockCommand.resume, 60.0), (.pause(.ill, until: nil), 120)] {
      let status = await lock.send(command, at: now + later).status
      #expect(status.isLocked && status.span == said.span)
    }
  }

  /// With nothing on, a pause that's lifted gives back what would have held.
  @Test func liftingAPauseGivesBackWhatWouldHaveHeld() async throws {
    let lock = StandInLock(person)
    let night = try at(person, 6, 23, 50, month: 10)
    let on = try #require(lock.status(at: night).span)
    _ = await lock.send(.pause(.away, until: nil), at: on.lock - 3600)
    #expect(!lock.status(at: night).isLocked)
    let status = await lock.send(.resume, at: night).status
    #expect(status.isLocked && status.span?.unlock == on.unlock)
  }
}

struct ClockChangeTests {
  /// The place, the evening before, the time asked for and when that is.
  @Test(arguments: [
    (
      "America/Toronto", Night(year: 2026, month: 3, day: 7), TimeOfDay(2, 30),
      "2026-03-08T07:00:00Z"
    ),
    (
      "America/Toronto", Night(year: 2026, month: 3, day: 7), TimeOfDay(3, 0),
      "2026-03-08T07:00:00Z"
    ),
    (
      "America/Toronto", Night(year: 2026, month: 10, day: 31), TimeOfDay(1, 30),
      "2026-11-01T05:30:00Z"
    ),
    (
      "America/Santiago", Night(year: 2026, month: 9, day: 5), TimeOfDay(0, 10),
      "2026-09-06T04:00:00Z"
    ),
    (
      "Australia/Lord_Howe", Night(year: 2026, month: 10, day: 3), TimeOfDay(2, 15),
      "2026-10-03T15:30:00Z"
    ),
  ])
  func aSkippedTimeIsTheFirstRealOne(zone: String, night: Night, time: TimeOfDay, said: String)
    throws
  {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: zone))
    #expect(try #require(night.date(at: time, in: calendar)).ISO8601Format() == said)
  }

  @Test(arguments: [Calendar.Identifier.buddhist, .japanese, .islamicUmmAlQura, .hebrew, .iso8601])
  func aNightIsTheSameOnEveryCalendar(id: Calendar.Identifier) throws {
    var usual = Calendar(identifier: .gregorian)
    var other = Calendar(identifier: id)
    usual.timeZone = try #require(TimeZone(identifier: "Asia/Bangkok"))
    other.timeZone = usual.timeZone
    let now = Date(timeIntervalSince1970: 1_798_200_000)
    let night = Night(containing: now, in: other)
    #expect(night == Night(containing: now, in: usual))
    #expect(night.adding(40, in: other) == night.adding(40, in: usual))
    #expect(night.weekday(in: other) == night.weekday(in: usual))
    #expect(
      night.span(lock: .init(23), unlock: .init(7), in: other)
        == night.span(lock: .init(23), unlock: .init(7), in: usual))
  }

  /// Whatever a phone counts its years by, and whichever day its week starts on, a night is the same day
  /// and weekday. Every day of 3 years, checked against the days themselves.
  @Test(
    arguments: [
      Calendar.Identifier.gregorian, .buddhist, .japanese, .islamicUmmAlQura, .hebrew, .iso8601,
    ], [1, 2, 7])
  func aNightIsTheSameDayWhereverTheWeekStarts(id: Calendar.Identifier, weekStarts: Int) throws {
    var days = Calendar(identifier: .gregorian)
    var phone = Calendar(identifier: id)
    days.timeZone = try #require(TimeZone(identifier: "America/Toronto"))
    phone.timeZone = days.timeZone
    phone.firstWeekday = weekStarts
    var noon = try #require(
      days.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 12)))
    var night = Night(year: 2026, month: 12, day: 20)
    for _ in 0..<1100 {
      let parts = days.dateComponents([.year, .month, .day, .weekday], from: noon)
      #expect(night == Night(year: parts.year!, month: parts.month!, day: parts.day!))
      #expect(night == Night(containing: noon, in: phone))
      #expect(night.weekday(in: phone) == parts.weekday)
      #expect(night.isWeekend(in: phone) == [6, 7].contains(parts.weekday))
      noon = try #require(days.date(byAdding: .day, value: 1, to: noon))
      night = night.adding(1, in: phone)
    }
  }

  /// A lock set for 2:30 am on the night the clocks go forward starts when 2:30 would have been, and
  /// still opens at the time it says.
  @Test func aLockInTheMissingHour() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "America/Toronto"))
    let span = try #require(
      Night(year: 2026, month: 3, day: 7).span(
        lock: .init(2, 30), unlock: .init(10), in: calendar))
    #expect(span.lock.ISO8601Format() == "2026-03-08T07:00:00Z")
    #expect(span.unlock.ISO8601Format() == "2026-03-08T14:00:00Z")
  }
}

struct OwnTests {
  enum Try: Codable, Equatable {
    case start(String)
    case stop
  }

  @Test func aCommandGoesOnlyToItsPart() throws {
    let command = try OwnCommand("tests", Try.start("coffee"))
    let carried = try JSONDecoder().decode(
      AppCommand.self, from: JSONEncoder().encode(AppCommand.own(command)))
    #expect(carried == .own(command))
    #expect(command.read(as: Try.self, for: "tests") == .start("coffee"))
    #expect(command.read(as: Try.self, for: "shop") == nil)
    #expect(command.read(as: Int.self, for: "tests") == nil)
  }

  @Test func whatAFeatureKeeps() {
    var own = OwnState()
    own[OwnKey<[String]>("home.order")] = ["week", "tasks"]
    #expect(own[OwnKey<[String]>("home.order")] == ["week", "tasks"])
    #expect(own[OwnKey<Int>("home.order")] == nil)
  }
}

struct WhatIsAskedForAndSaid {
  @Test func aNoIsKeptAndNoAnswerMeansNotAsked() {
    let phone = Snapshot.standIn(allowed: [.reminders: false])
    #expect(phone.allowed[.reminders] == false)
    #expect(phone.allowed[.speech] == nil)
  }

  @Test func theStandInMessagesAreQuietAfterSendFewer() async {
    let messages = StandInMessages()
    let phone = Snapshot.standIn()
    #expect(messages.message(for: phone) != nil)
    await messages.answered("lock-time", .fewer, at: phone.now)
    #expect(messages.answers == [.fewer])
    #expect(messages.message(for: phone) == nil)
  }

  @Test func sleepingInTheDayIsAFactOnlyWhenTicked() {
    var person = People.losesTrack
    let now = Snapshot.standIn().now
    #expect(Facts.standIn(person, at: now).value(.fallsAsleepInDay, at: now) == nil)
    person.sleepyByDay = true
    #expect(Facts.standIn(person, at: now).value(.fallsAsleepInDay, at: now) == true)
  }
}

struct WhatTheRealLockAlsoDoes {
  private let night = Night(year: 2026, month: 12, day: 23)

  private func at(_ hour: Int, _ minute: Int = 0) -> Date {
    night.date(at: .init(hour, minute), in: People.losesTrack.calendar) ?? .distantPast
  }

  @Test func anEarlyLockEndsAfterTheWaitAndCanBeCalledOff() async {
    let lock = StandInLock(People.losesTrack)
    _ = await lock.send(.lockNow(from: .app), at: at(21))
    let asked = await lock.send(.endEarlyLock, at: at(21, 30))
    #expect(asked.status.state == .waiting(opens: at(21, 31)))
    _ = await lock.send(.keepLocked, at: at(21, 30))
    #expect(lock.status(at: at(21, 32)).isLocked)
    _ = await lock.send(.endEarlyLock, at: at(21, 40))
    #expect(lock.status(at: at(21, 41)).state == .open)
    #expect(lock.status(at: at(23, 30)).isLocked)
  }

  @Test func aLateTapOnUndoCountsOnlyFromAWidget() async {
    let lock = StandInLock(People.losesTrack)
    _ = await lock.send(.lockNow(from: .app), at: at(21))
    let late = await lock.send(.undo(from: .app), at: at(21, 3))
    #expect(late == .refused(.tooLate, late.status))
    #expect(await lock.send(.undo(from: .widget), at: at(21, 3)).status.state == .open)
  }

  @Test func appsChosenDuringALockStartWhenItEnds() async {
    let lock = StandInLock(People.losesTrack)
    let now = await lock.send(.choose(AppChoice(count: 3)), at: at(20))
    #expect(now.status.apps == 3)
    let during = await lock.send(.choose(AppChoice(count: 1)), at: at(23, 30))
    #expect(during == .fromMorning(during.status) && during.status.apps == 3)
    #expect(lock.status(at: at(12).addingTimeInterval(86_400)).apps == 1)
  }

  @Test func urgentOpensWithNoTimerAndSaysSo() async {
    let lock = StandInLock(People.losesTrack)
    lock.refuseTimers(true)
    let five = await lock.send(.unlock(.fiveMinutes), at: at(23, 30))
    #expect(five == .refused(.timerRefused, five.status))
    #expect(await lock.send(.unlock(.urgent), at: at(23, 30)).status.hasNoTimerToLock)
  }

  @Test func underFifteenMinutesIsTooShort() async {
    let lock = StandInLock(People.losesTrack)
    let short = Span(lock: at(21), unlock: at(21, 10))
    let answer = await lock.send(.tonight(short), at: at(20))
    #expect(answer == .refused(.tooShort, answer.status))
  }
}
