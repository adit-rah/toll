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
    let answer = await lock.send(.undo, at: tap.addingTimeInterval(3600))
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

  @Test func laterIsAnHourAtMost() async throws {
    let lock = StandInLock(person)
    let evening = try at(person, 23, 20)
    let own = try #require(lock.status(at: evening).span?.lock)
    let answer = await lock.send(.lockLater(own.addingTimeInterval(3660)), at: evening)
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
        .lockNow(from: .app), .undo, .lockLater(now + 1800), .turnIn(now + 900, with: UUID()),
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
