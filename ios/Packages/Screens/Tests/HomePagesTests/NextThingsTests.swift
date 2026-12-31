import Foundation
import Pages
import Promises
import StandIns
import Testing
import Words

@testable import HomePages

/// The one rule for home's list, minute by minute.
@Suite struct NextThingsTests {
  private static let reminder = SharedWords(name: .current).reminder.text

  private static func day(
    _ person: Person, _ night: Night = Night(year: 2026, month: 12, day: 23)
  ) -> [Snapshot] {
    (0..<1440).map { .standIn(person, at: TimeOfDay(minutes: 720 + $0), night: night) }
  }

  private func list(_ now: Snapshot) -> [String] { home(now).rowLines }

  /// What's true of the list whatever the day.
  private func faults(_ now: Snapshot) -> String? {
    let all = now.coming()
    if all.map(\.at) != all.map(\.at).sorted() { return "not soonest first" }
    if all.contains(where: { $0.at <= now.now && !$0.isOn(at: now.now) }) { return "it's past" }
    let timed = all.filter { $0.at > .distantPast }
    if timed.contains(where: { $0.at.timeIntervalSince(now.now) > 36 * 3600 }) {
      return "another day's"
    }
    for (index, thing) in all.enumerated()
    where all[..<index].contains(where: { $0.what == thing.what }) {
      return "\(thing.what) twice"
    }
    let page = home(now)
    if page.buttons.contains("I’m outside"), all.first?.what != .line(.goOutside) {
      return "outside is asked, and isn't due"
    }
    if page.rows.count > 4 { return "\(page.rows.count) lines" }
    return nil
  }

  @Test(arguments: People.all)
  func aWholeDaySoonestFirstAndNothingPast(person: Person) {
    let wrong = Self.day(person).compactMap { now in
      faults(now).map { "\(now.clock(now.now)) \($0)" }
    }
    #expect(wrong.prefix(3) == [])
  }

  /// The night after a weekend, and both nights the clocks change: the same lines at the same times.
  @Test(arguments: [
    Night(year: 2026, month: 12, day: 26), Night(year: 2027, month: 3, day: 13),
    Night(year: 2027, month: 11, day: 6),
  ])
  func anOddNightKeepsItsOrderAndItsTimes(night: Night) {
    for person in People.all {
      let days = Self.day(person, night).enumerated().filter { $0.offset % 5 == 0 }.map(\.element)
      #expect(days.compactMap(faults).prefix(3) == [], "\(person.id)")
    }
    let evening = Snapshot.standIn(at: TimeOfDay(20, 0), night: night)
    #expect(
      evening.coming().prefix(3).map { evening.clock($0.at).plain }
        == ["9:30 pm", "10:40 pm", "11:00 pm"])
  }

  /// The time left is what really passes, also over a night that's an hour short.
  @Test func theTimeLeftCountsTheHourThatIsSkipped() {
    let night = Night(year: 2027, month: 3, day: 13)
    var now = Snapshot.standIn(at: TimeOfDay(23, 0), night: night)
    let lock = night.date(at: TimeOfDay(3, 30), in: now.calendar) ?? now.now
    let unlock = night.date(at: TimeOfDay(9, 0), in: now.calendar) ?? now.now
    now.lock = LockStatus(
      .open, span: Span(lock: lock, unlock: unlock), apps: 6, unlocksLeft: 3, version: 0)
    #expect(home(now).headline?.below == "3 h 30 min left")
  }

  @Test func theEveningAsItGoes() {
    #expect(
      list(at(20, 15)) == [
        "9:30 pm Free time", "10:40 pm Dim the lights", "11:00 pm \(Self.reminder)",
      ])
    #expect(home(at(20, 15)).headline?.below == "2 h 55 min left")
    #expect(
      list(at(21, 50)) == [
        "Now Free time until 10:30", "10:40 pm Dim the lights", "11:00 pm \(Self.reminder)",
      ])
    #expect(home(at(21, 50)).headline?.below == "1 h 20 min left")
    #expect(
      list(at(22, 45)) == [
        "11:00 pm \(Self.reminder)", "11:10 pm Apps lock", "7:00 am Apps unlock",
      ])
    #expect(home(at(22, 45)).headline?.below == "25 min left")
    // As a thing's time comes, it leaves, and what's left of the last minute is still a minute.
    #expect(list(at(23, 0)) == ["11:10 pm Apps lock", "7:00 am Apps unlock"])
    #expect(home(at(23, 9)).headline?.below == "1 min left")
  }

  @Test func theMorningAsItGoes() {
    var now = at(7, 5)
    now.facts[.lastNightMinutes] = Fact(433, source: .measured(nights: 28), asOf: now.now)
    #expect(home(now).said == "You slept 7 h 13 min")
    #expect(list(now) == ["7:30 am Go outside", "2:50 pm Last coffee", "9:30 pm Free time"])
    #expect(list(at(7, 35)).first == "Now Go outside")
    #expect(list(at(7, 40)).first == "2:50 pm Last coffee")
  }

  @Test func someoneWhoSleepsByDayHasTheLockAndTheUnlockInOrder() {
    let person = People.shiftWorker
    let morning = Snapshot.standIn(person, at: TimeOfDay(6, 0))
    #expect(list(morning) == ["8:30 am Apps lock", "4:00 pm Apps unlock"])
    #expect(home(morning).headline?.below == "2 h 30 min left")
  }

  @Test func onlyTheLockIsTwoLines() {
    #expect(list(at(20, 0, People.insomnia)) == ["1:00 am Apps lock", "6:30 am Apps unlock"])
  }

  @Test func withNoPlanTheLocksOwnTimesAreListed() {
    var now = at(20, 0)
    (now.plan, now.tonight, now.freeTime) = (nil, nil, nil)
    #expect(list(now) == ["11:10 pm Apps lock", "7:00 am Apps unlock"])
  }

  /// What still happens without a lock is listed. What's timed for the lock isn't.
  @Test(arguments: [LockState.broken(.accessOff), .notSetUp(.times), .away])
  func withLockingOffOnlyWhatStillHappensIsListed(state: LockState) {
    #expect(list(at(18, 20, state: state)) == ["9:30 pm Free time"])
  }

  /// A lock moved for tonight moves its line.
  @Test func aLockMovedLaterIsListedAtItsNewTime() async {
    let lock = StandInLock(People.losesTrack)
    _ = await lock.send(.lockLater(moment(23, 40)), at: moment(22, 45))
    let lines = list(snapshot(lock, at(23, 5)))
    #expect(lines == ["11:40 pm Apps lock", "7:00 am Apps unlock"])
  }

  private func study(_ name: String, _ from: Int, weekdays: Set<Int> = Set(1...7)) -> DaytimeLock {
    DaytimeLock(
      id: UUID(), name: name, weekdays: weekdays, from: .init(from, 0), to: .init(from + 2, 0))
  }

  /// The lock's own answer to what locks next, which is the first of these.
  private func daytime(
    _ locks: [DaytimeLock], at hour: Int, skipped: Set<UUID> = [], apps: [UUID: Int] = [:]
  ) -> Snapshot {
    var now = at(hour, 0)
    now.daytime = locks
    now.lock = LockStatus(
      now.lock.state, span: now.lock.span, apps: 6, unlocksLeft: 3, version: 0, daytimeApps: apps,
      skippedToday: skipped)
    let first = locks[0]
    let starts = moment(first.from.hour, first.from.minute)
    now.lock.next = NextLock(
      starts: starts, ends: starts + 7200, daytime: first.id, name: first.name)
    return now
  }

  /// A daytime lock is one of the next things, by its own name at its own time, and is said once.
  @Test func aDaytimeLockStandsAtItsTimeByItsName() {
    let one = study("Study", 16)
    var now = daytime([one], at: 14)
    #expect(list(now) == ["2:50 pm Last coffee", "4:00 pm Study", "9:30 pm Free time"])
    #expect(home(now).texts.allSatisfy { !$0.contains("Study") })
    // Nothing about it waits for room or for a choice.
    for hidden in [[], Set(HomeOrder.Part.allCases)] {
      now.own[.homeOrder] = HomeOrder(hidden: hidden)
      #expect(list(now).filter { $0.contains("Study") } == ["4:00 pm Study"])
    }
    var state = Home.State()
    let row = home(now).rows.first { $0.name.text.plain == "Study" }
    #expect(row.map { Home.tap(.tap($0.id), on: .tonight, &state, now) } == [.go(.lockedApps)])
  }

  @Test func eachDaytimeLockOfTheDayHasItsOwnLine() {
    let (one, two) = (study("Study", 15), study("Walk", 18))
    #expect(
      list(daytime([one, two], at: 14)) == ["2:50 pm Last coffee", "3:00 pm Study", "6:00 pm Walk"])
    let ids = home(daytime([one, two], at: 14)).rows.map(\.id)
    #expect(Set(ids).count == ids.count)
  }

  /// Nobody is told of a lock that won't come: skipped, off, on another day or with no apps.
  @Test func aDaytimeLockThatWontComeIsntListed() {
    let one = study("Study", 15)
    var off = study("Walk", 18)
    off.on = false
    let two = study("Walk", 18)
    let none = [
      daytime([one, off], at: 14), daytime([one, study("Walk", 18, weekdays: [])], at: 14),
      daytime([one, two], at: 14, skipped: [two.id]),
      daytime([one, two], at: 14, apps: [one.id: 2, two.id: 0]),
    ]
    for now in none { #expect(!list(now).contains("6:00 pm Walk")) }
    // The lock can't tell what's next, so nothing here does.
    var unknown = daytime([one], at: 14)
    unknown.lock.next = nil
    #expect(!list(unknown).contains("3:00 pm Study"))
  }

  /// Nothing drawn by the big time says it can be tapped, so "Apps lock" opens the same page, and
  /// VoiceOver says what the time opens.
  @Test func theBigTimeAndAppsLockOpenTonight() throws {
    var state = Home.State()
    let now = at(22, 45)
    let page = home(now)
    guard case .bigTime(_, _, let below, _, let opens)? = page.parts.first else {
      Issue.record("no big time")
      return
    }
    #expect(opens == "tonight" && below?.text.plain == "25 min left")
    #expect(below?.voice.plain == "25 minutes left. Opens what will happen tonight, and why")
    for id in ["tonight", "lock"] {
      #expect(Home.tap(.tap(id), on: .tonight, &state, now) == [.go(.tonightWhy)], "\(id)")
    }
    #expect(page.rows.contains { $0.id == "lock" })
  }

  /// Each line opens the thing it names.
  @Test func everyLineOpensItsOwnPage() {
    for person in People.all {
      for now in Self.day(person).enumerated().filter({ $0.offset % 15 == 0 }).map(\.element) {
        var state = Home.State()
        for row in home(now).rows {
          let steps = Home.tap(.tap(row.id), on: .tonight, &state, now)
          guard case .go? = steps.last else {
            Issue.record("\(row.id) opens nothing at \(now.clock(now.now))")
            continue
          }
        }
      }
    }
  }
}
