import Foundation
import Testing

@testable import Lock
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
