import Foundation
import Testing

@testable import TollCore

/// D148 (#256): what wakes the monitor at a lock's end when another zone's hours don't, a wake that
/// can't read the state, and what Tonight shows while a lock from another zone runs.
struct TimeZoneTonightTests {
  let sleep = BlockID("sleep")
  let tokyo = calendar("Asia/Tokyo")
  let end = date(2026, 11, 18, 7)
  func plain(_ text: String) -> String { text.replacingOccurrences(of: "\u{202F}", with: " ") }

  func lockedInLondon() -> DuskState {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 16, 9)
    s.trial.start = date(2026, 11, 16, 9)
    s.trial.purchased = true
    s.screenTimeAllowed = true
    run(&s, date(2026, 11, 17, 23), .windowStart)
    return s
  }

  func line(_ at: Date, _ cause: ReconcileCause, active: [BlockID]) -> Transition {
    Transition(
      at: at, cause: cause, blockOn: !active.isEmpty, changed: false, home: true,
      inWindow: !active.isEmpty, entitled: true, door: nil, active: active, screenTime: true)
  }

  // MARK: The monitor

  /// Tokyo's windows wake the monitor at 7 am Tokyo and after it, not at 7 am London: a one-off
  /// wake at the lock's end is asked for, and none while the zone's own hours end it.
  @Test func aWakeAtTheEndIsAskedForOnlyWhenTheZonesHoursDontGiveOne() {
    var s = lockedInLondon()
    #expect(run(&s, date(2026, 11, 17, 23, 1)).hold == nil)
    #expect(run(&s, date(2026, 11, 17, 23, 2), calendar: tokyo).hold == end)
    #expect(run(&s, date(2026, 11, 17, 23, 3), calendar: calendar("Europe/Paris")).hold == end)
    #expect(run(&s, date(2026, 11, 17, 23, 4)).hold == nil)
    _ = run(&s, date(2026, 11, 17, 23, 5), calendar: tokyo)
    #expect(run(&s, end, .windowEnd, calendar: tokyo).hold == nil)
  }

  struct ZoneClock: TollClock {
    var now: Date
    var zone: String
    var monotonic: MonotonicInstant? {
      MonotonicInstant(bootID: "b", seconds: now.timeIntervalSinceReferenceDate)
    }
    var timeZone: TimeZone { TimeZone(identifier: zone) ?? .gmt }
  }

  /// Through the coordinator: the wake is handed to the schedule port, and dropped once the zone's
  /// own windows end the lock again.
  @Test func theCoordinatorHandsTheWakeToTheMonitor() {
    let (coordinator, fakes, store) = CoordinatorTests().make()
    coordinator.run(
      .edit,
      [
        .finishSetup(sleep: sleepBlock(), home: homePlace, trialStart: date(2026, 11, 17, 15)),
        .presence(homePlace.id, Presence(isInside: true, at: date(2026, 11, 17, 23))),
      ], clock: ZoneClock(now: date(2026, 11, 17, 23), zone: "Europe/London"))
    #expect(fakes.holds.last == .some(nil))
    coordinator.run(
      .foreground, clock: ZoneClock(now: date(2026, 11, 17, 23, 5), zone: "Asia/Tokyo"))
    #expect(fakes.holds.last == end)
    #expect(fakes.heldFile == end)
    #expect(store.load().runtime.active[sleep] == end)
    coordinator.run(
      .foreground, clock: ZoneClock(now: date(2026, 11, 18, 1), zone: "Europe/London"))
    #expect(fakes.holds.last == .some(nil))
    #expect(fakes.heldFile == nil)
  }

  /// The hold is kept in `windows.json` beside the hours as an instant, so the unread path needs
  /// neither DeviceActivity nor the zone (D148, D149): read back the same in any zone.
  @Test func theFileKeepsTheHoldAsAnInstant() throws {
    let file = WindowsFile(
      url: FileManager.default.temporaryDirectory.appending(
        path: "windows-\(UUID().uuidString).json"))
    file.keep(.everyDay(usual), hold: end)
    #expect(file.readHold() == end)
    #expect(file.read() == .everyDay(usual))
    file.keep(.everyDay(usual), hold: nil)
    #expect(file.readHold() == nil)
  }

  /// Through the coordinator, a wake that can't read the state keeps the shield while the file's
  /// hold is still to come, and lifts after it.
  @Test func anUnreadWakeKeepsTheShieldUntilTheFilesHold() {
    for (at, holds) in [(date(2026, 11, 18, 0, 1), true), (date(2026, 11, 18, 7, 1), false)] {
      let fakes = CoordinatorTests.Fakes()
      fakes.registered = [usual]
      fakes.file = .everyDay(usual)
      fakes.heldFile = end
      let coordinator = Coordinator(
        store: NightEndTests.Unreadable(), shield: fakes, schedule: fakes, log: fakes)
      coordinator.run(.sweepEnd, clock: ZoneClock(now: at, zone: "Asia/Tokyo"))
      #expect(fakes.shields.isEmpty == holds)
    }
  }

  /// Before the first unlock after a restart the state can't be read. A wake after an end lifts
  /// when no window holds now, unless the wake at a lock's end is still to come: then the lock
  /// from another zone is still on, and it stays (fail closed).
  @Test func aWakeThatCantReadKeepsALockWhoseEndIsToCome() {
    let now = date(2026, 11, 18, 0, 1)
    #expect(
      NightEnd.liftsUnread(.sweepEnd, now: now, hours: .everyDay(usual), hold: nil, calendar: tokyo)
    )
    #expect(
      !NightEnd.liftsUnread(
        .sweepEnd, now: now, hours: .everyDay(usual), hold: end, calendar: tokyo))
    #expect(
      NightEnd.liftsUnread(
        .windowEnd, now: end, hours: .everyDay(usual), hold: end, calendar: tokyo))
  }

  // MARK: Tonight

  /// In Tokyo at 8 am: locked until 4 pm, the strip draws the London night as on, 7:30 am to
  /// 4 pm there, with Tokyo's night after it, and the band is the night's.
  @Test func tonightShowsTheLockUntilItsEndInTheNewZone() throws {
    var s = lockedInLondon()
    let now = date(2026, 11, 17, 23, 1)
    run(&s, now, calendar: tokyo)
    let home = HomeSnapshot(state: s, log: [], now: now, calendar: tokyo)
    guard case .blocked(let until, _) = home.hero else {
      Issue.record("not locked: \(home.hero)")
      return
    }
    #expect(until == end)
    let strip = try #require(home.timeline)
    let on = try #require(strip.segments.first { $0.isNight && $0.state == .on })
    #expect(plain(on.hours) == "7:30 am – 4:00 pm")
    #expect(strip.segments.contains { $0.isNight && $0.state == .later })
    #expect(!home.band.items.contains(.missedNight))
  }

  /// Moved to Auckland (11 pm London is noon the next day there): Auckland's hours for that night
  /// ended five hours before the London night locked, and its lines fall on the next night by
  /// Auckland's noon. It did lock, in London, so it isn't called missed while it runs or after.
  @Test func theNightThatLockedElsewhereIsntCalledMissed() {
    let auckland = calendar("Pacific/Auckland")
    var s = lockedInLondon()
    let log = [
      line(date(2026, 11, 17, 9), .foreground, active: []),
      line(date(2026, 11, 17, 23), .windowStart, active: [sleep]),
      line(date(2026, 11, 17, 23, 1), .foreground, active: [sleep]),
      line(end, .weekTurn, active: []),
    ]
    run(&s, date(2026, 11, 17, 23, 1), calendar: auckland)
    #expect(!MissedNight.check(s, log: log, now: date(2026, 11, 17, 23, 1), calendar: auckland))
    let after = date(2026, 11, 18, 8)
    run(&s, after, .weekTurn, calendar: auckland)
    #expect(!MissedNight.check(s, log: log, now: after, calendar: auckland))
    // The same night with no lock at all is still said.
    #expect(MissedNight.check(s, log: [log[0], log[3]], now: after, calendar: auckland))
  }
}
