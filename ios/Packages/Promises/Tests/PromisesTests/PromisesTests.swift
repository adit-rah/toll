import Foundation
import StandIns
import Testing

@testable import Promises

struct TimeTests {
  let calendar = People.losesTrack.calendar

  func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int = 0) throws -> Date {
    try #require(
      calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min)))
  }

  @Test func aNightBelongsToTheEveningItStarts() throws {
    let friday = Night(year: 2026, month: 12, day: 25)
    #expect(Night(containing: try at(2026, 12, 25, 12), in: calendar) == friday)
    #expect(Night(containing: try at(2026, 12, 26, 0, 30), in: calendar) == friday)
    #expect(Night(containing: try at(2026, 12, 26, 11, 59), in: calendar) == friday)
    #expect(
      Night(containing: try at(2026, 12, 26, 12), in: calendar) == friday.adding(1, in: calendar))
    #expect(friday.isWeekend(in: calendar))
  }

  @Test func timesFallInTheNightTheyBelongTo() throws {
    let night = Night(year: 2026, month: 12, day: 31)
    #expect(night.date(at: .init(23, 10), in: calendar) == (try at(2026, 12, 31, 23, 10)))
    #expect(night.date(at: .init(7), in: calendar) == (try at(2027, 1, 1, 7)))
    #expect(night.adding(1, in: calendar) == Night(year: 2027, month: 1, day: 1))
  }

  /// Every night of two years, in every person's time zone: noon to noon has no gap and no overlap,
  /// and a time that the clocks skip still has a moment.
  @Test(arguments: ["America/Toronto", "Australia/Lord_Howe", "Asia/Kolkata", "Europe/London"])
  func everyNightFollowsTheLast(zone: String) throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: zone))
    var night = Night(year: 2026, month: 1, day: 1)
    for _ in 0..<730 {
      for time in [TimeOfDay(23, 10), .init(1, 30), .init(2, 15), .init(7)] {
        let date = try #require(night.date(at: time, in: calendar))
        #expect(Night(containing: date, in: calendar) == night)
        let shown = calendar.dateComponents([.hour, .minute], from: date)
        let off = TimeOfDay(shown.hour ?? 0, shown.minute ?? 0).minutes(to: time)
        #expect(abs(off) <= 60, "a skipped time stays close")
      }
      let next = night.adding(1, in: calendar)
      #expect(next > night)
      #expect(next.adding(-1, in: calendar) == night)
      night = next
    }
  }

  @Test func theClockWrapsAndGoesTheShortWay() {
    #expect(TimeOfDay(0, 10).adding(-30) == .init(23, 40))
    #expect(TimeOfDay(23, 40).minutes(to: .init(0, 10)) == 30)
    #expect(TimeOfDay(0, 10).minutes(to: .init(23, 40)) == -30)
    #expect(TimeOfDay(23, 57).rounded(to: 5) == .init(23, 55))
    #expect(TimeOfDay(23, 58).rounded(to: 5) == .init(0))
  }
}

struct FactTests {
  let now = Date(timeIntervalSince1970: 1_800_000_000)

  @Test func aFactEnds() {
    let free = Fact(true, source: .told, asOf: now, ends: now.addingTimeInterval(60))
    #expect(free.value(at: now) == true)
    #expect(free.value(at: now.addingTimeInterval(60)) == nil)
  }

  @Test func aFactAnOlderBuildDoesNotKnowIsCarriedAlong() throws {
    var facts = Facts()
    facts[.asleep] = Fact(.init(23, 40), within: 35, source: .measured(nights: 22), asOf: now)
    facts[FactKey<[String]>("from.a.newer.build")] = Fact(["a"], source: .told, asOf: now)
    let kept = try JSONDecoder().decode(Facts.self, from: JSONEncoder().encode(facts))
    #expect(kept == facts)
    #expect(kept.ids == ["asleep.weeknight", "from.a.newer.build"])
    #expect(kept.value(.asleep, at: now) == .init(23, 40))
    #expect(kept.value(.awake, at: now) == nil)
  }
}

struct PromiseTests {
  @Test func aFriendsLightIsNeverOnAtNight() {
    let look = WindowLook(window: .rooftops, shape: .plain, frame: .night)
    #expect(!FriendWindow(look: look, hour: .night, lightIsOn: true).lightIsOn)
  }

  @Test func aFileAboutHealthIsNeverInABackup() {
    let file = SavedFile(
      "a", holds: "", writer: .app, kept: .always, inBackup: true, aboutHealth: true)
    #expect(!file.inBackup)
  }

  @Test func theFiveMinutesAreNightButNotLocked() {
    let open = LockStatus(
      .unlocked(.urgent, locksAgain: .distantFuture), span: nil, apps: 6, unlocksLeft: 3, version: 1
    )
    #expect(open.isNight && !open.isLocked)
    let due = LockStatus(.due, span: nil, apps: 6, unlocksLeft: 3, version: 1)
    #expect(!due.isLocked, "nothing says locked until a lock was recorded")
  }
}

struct StandInTests {
  @Test func twelvePeople() {
    #expect(Set(People.all.map(\.id)).count == 12)
  }

  @Test(arguments: People.all.map(\.id))
  func everyoneHasALockAndAPlan(id: String) throws {
    let person = try #require(People.all.first { $0.id == id })
    let snapshot = Snapshot.standIn(person)
    let span = try #require(snapshot.lock.span)
    #expect(span.unlock > span.lock && span.minutes <= 14 * 60)
    let plan = try #require(snapshot.plan)
    #expect(plan.line(.lock)?.time == snapshot.usual?.byWeekday[4]?.lock)
    #expect(snapshot.tonight?.lines.map(\.at) == snapshot.tonight?.lines.map(\.at).sorted())
    if person.situation.contains(.justTheLock) { #expect(plan.lines.count == 2) }
  }

  @Test func lockNowThenUndo() async throws {
    let lock = StandInLock(People.losesTrack)
    let snapshot = Snapshot.standIn(at: .init(22))
    #expect(lock.status(at: snapshot.now).state == .open)
    #expect(await lock.send(.lockNow(from: .widget), at: snapshot.now).status.isLocked)
    #expect(await lock.send(.undo(from: .app), at: snapshot.now).status.state == .open)
    let morning = Snapshot.standIn(at: .init(12, 30))
    #expect(
      await lock.send(.lockNow(from: .app), at: morning.now)
        == .refused(.tooEarly, lock.status(at: morning.now)))
  }

  @Test func aNoteNeedsAPassAndTheRightLength() async throws {
    let office = StandInPostOffice()
    let (mine, theirs) = (StandInPost(office), StandInPost(office))
    let box = try await theirs.openBox(deliverTo: nil)
    let pass = WritePass(secret: "s")
    let note = SealedNote(bytes: Data(count: SealedNote.length), shows: false)
    // Without the pass it's dropped, and the sender isn't told.
    try await mine.leave(note, in: box, pass: pass)
    #expect(try await theirs.collect().isEmpty)
    try await theirs.allow(pass)
    try await mine.leave(note, in: box, pass: pass)
    #expect(try await theirs.collect() == [note])
    #expect(try await theirs.collect().isEmpty)
    await #expect(throws: PostError.notANote) {
      try await mine.leave(.init(bytes: Data(count: 3), shows: false), in: box, pass: pass)
    }
    try await theirs.closeBox()
    try await mine.leave(note, in: box, pass: pass)
  }
}
