import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// VoiceOver says what the pictures mean (D157): Your sky's nights and its figures, complete or
/// part drawn, and Tonight's strip's night in one sentence before its parts.
struct SpokenSkyAndStripTests {
  func plain(_ text: String?) -> String? { text?.replacingOccurrences(of: "\u{202F}", with: " ") }

  // MARK: Your sky

  @Test func noNightsSaysTheEmptySkysLine() {
    #expect(
      Sky(nights: 0, newestIsNew: false).spoken
        == "Your sky. Your first star comes with your first locked night.")
  }

  @Test func oneNightIsTheFirstFiguresFirstStar() {
    #expect(
      Sky(nights: 1, newestIsNew: false).spoken
        == "Your sky. 1 night locked. The Big Dipper has its first star.")
    #expect(
      Sky(nights: 5, newestIsNew: false).spoken
        == "Your sky. 5 nights locked. The Big Dipper has 5 stars so far.")
  }

  /// Some figures complete, one being drawn: its stars so far, never its total (D79).
  @Test func someCompleteAndOnePartDrawn() {
    #expect(
      Sky(nights: 23, newestIsNew: false).spoken
        == "Your sky. 23 nights locked. The Big Dipper, Cassiopeia and the Little Dipper "
        + "complete; Orion has 4 stars so far.")
    #expect(
      Sky(nights: 12, newestIsNew: false).spoken
        == "Your sky. 12 nights locked. The Big Dipper and Cassiopeia complete.")
    #expect(
      Sky(nights: 8, newestIsNew: false).spoken
        == "Your sky. 8 nights locked. The Big Dipper complete; Cassiopeia has its first star.")
    // Past four, the figures complete are counted, not named.
    #expect(
      Sky(nights: 38, newestIsNew: false).spoken
        == "Your sky. 38 nights locked. 5 constellations complete; Lyra has 2 stars so far.")
    for nights in 1...200 {
      let spoken = Sky(nights: nights, newestIsNew: true).spoken
      #expect(!spoken.contains(" of "), "no total: \(spoken)")
    }
  }

  /// Every figure drawn, and on the second pass, with no figure part drawn and nothing "completed"
  /// again by a star lit a second time.
  @Test func allComplete() {
    #expect(
      Sky(nights: 150, newestIsNew: false).spoken
        == "Your sky. 150 nights locked. All 23 constellations complete.")
    #expect(
      Sky(nights: 157, newestIsNew: true).spoken
        == "Your sky. 157 nights locked. All 23 constellations complete.")
  }

  /// The morning last night's star completed a figure, landmarks (D79) included, says so while the
  /// star is new; the same sky after the next night starts doesn't.
  @Test func landmarks() {
    #expect(
      Sky(nights: 7, newestIsNew: true).spoken
        == "Your sky. 7 nights locked. The Big Dipper complete. Last night's star completed the "
        + "Big Dipper.")
    #expect(
      Sky(nights: 30, newestIsNew: true).spoken
        == "Your sky. 30 nights locked. The Big Dipper, Cassiopeia, the Little Dipper and Orion "
        + "complete. Last night's star completed Orion.")
    #expect(
      Sky(nights: 100, newestIsNew: true).spoken
        == "Your sky. 100 nights locked. 14 constellations complete. Last night's star completed "
        + "Pegasus.")
    #expect(!Sky(nights: 30, newestIsNew: false).spoken.contains("Last night"))
    // Not a landmark, still said: the 12th night completes Cassiopeia.
    #expect(
      Sky(nights: 12, newestIsNew: true).spoken.hasSuffix(
        "Last night's star completed Cassiopeia."))
    // A new star that completes nothing says nothing more.
    #expect(!Sky(nights: 23, newestIsNew: true).spoken.contains("Last night"))
  }

  /// The names are the ones the sky sets beside its figures.
  @Test func namesAreTheSkys() {
    for nights in [7, 12, 18, 30] {
      let sky = Sky(nights: nights, newestIsNew: false)
      for name in sky.drawing.names.map(\.text) {
        #expect(sky.spoken.contains(name), "\(name)")
      }
    }
  }

  // MARK: Tonight's strip

  func day(_ state: DuskState, _ now: Date, blocking: Bool = true) -> DayTimeline {
    DayTimeline(state: state, now: now, calendar: london, blocking: blocking)
  }

  @Test func theEveningSaysWhenAppsLockAndOpen() {
    #expect(
      plain(day(setUp(), date(2026, 11, 17, 19, 18)).summary)
        == "Tonight, apps lock at 10:30 pm and open at 7:00 am.")
  }

  /// The lock's own times: the gap before bed and the buffer after waking count.
  @Test func theTimesAreTheLocks() {
    var s = setUp()
    s.gap.minutes = 30
    let summary = plain(day(s, date(2026, 11, 17, 19)).summary)
    #expect(summary?.hasPrefix("Tonight, apps lock at 10:00 pm") == true)
  }

  @Test func eachStateInOneSentence() {
    var on = setUp()
    run(&on, date(2026, 11, 17, 23))
    #expect(plain(day(on, date(2026, 11, 17, 23)).summary) == "Apps are locked until 7:00 am.")
    #expect(day(on, date(2026, 11, 17, 23), blocking: false).summary == "Nothing locks tonight.")
    #expect(
      plain(day(setUp(home: false), date(2026, 11, 17, 23)).summary)
        == "Apps lock once you're home, until 7:00 am.")
    var door = Door(waitEndsAt: date(2026, 11, 17, 23, 1))
    door.openedAt = date(2026, 11, 17, 23, 1)
    door.expiresAt = date(2026, 11, 17, 23, 11)
    on.door = door
    let home = HomeSnapshot(state: on, log: [], now: date(2026, 11, 17, 23, 5), calendar: london)
    #expect(plain(home.timeline?.summary) == "Your night is paused and ends at 7:00 am.")
    for summary in [Copy.Strip.summary(.later, from: "a", to: "b")]
      + [.on, .paused, .away, .waiting, .ended, .off].map({
        Copy.Strip.summary($0, from: "a", to: "b")
      })
    {
      #expect(summary.filter { $0 == "." }.count == 1, "one sentence: \(summary)")
      #expect(!summary.lowercased().contains("block"), "the night isn't a block: \(summary)")
    }
  }

  @Test func withNoNightThereIsNoSentence() {
    #expect(day(DuskState(), date(2026, 11, 17, 15)).summary == nil)
  }
}
