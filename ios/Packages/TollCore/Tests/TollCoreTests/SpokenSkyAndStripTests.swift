import Foundation
import Testing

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
        == "Your sky. 1 night locked. The Big Dipper has 1 of 7 stars.")
  }

  /// The ticket's case: some figures complete, one being drawn, with its lit stars of all.
  @Test func someCompleteAndOnePartDrawn() {
    #expect(
      Sky(nights: 23, newestIsNew: false).spoken
        == "Your sky. 23 nights locked. The Big Dipper, Cassiopeia and the Little Dipper "
        + "complete; Orion has 4 of 11 stars.")
    #expect(
      Sky(nights: 12, newestIsNew: false).spoken
        == "Your sky. 12 nights locked. The Big Dipper and Cassiopeia complete.")
    #expect(
      Sky(nights: 9, newestIsNew: false).spoken
        == "Your sky. 9 nights locked. The Big Dipper complete; Cassiopeia has 2 of 5 stars.")
  }

  /// Every figure drawn, and on the second pass, with no figure part drawn and nothing "completed"
  /// again by a star lit a second time.
  @Test func allComplete() {
    let every = Sky(nights: 150, newestIsNew: false).spoken
    #expect(
      every.hasPrefix("Your sky. 150 nights locked. All 23 constellations complete: the Big "))
    #expect(every.hasSuffix(", Aries and Draco."))
    #expect(!every.contains(" has "))
    let again = Sky(nights: 157, newestIsNew: true).spoken
    #expect(again.hasPrefix("Your sky. 157 nights locked. All 23 constellations complete: "))
    #expect(!again.contains("Last night"))
  }

  /// A landmark morning (D79) says which figure last night's star completed, while it's new; the
  /// same sky after the next night starts doesn't.
  @Test func landmarks() {
    #expect(
      Sky(nights: 7, newestIsNew: true).spoken
        == "Your sky. 7 nights locked. The Big Dipper complete. Last night's star completed the "
        + "Big Dipper.")
    #expect(
      Sky(nights: 30, newestIsNew: true).spoken
        == "Your sky. 30 nights locked. The Big Dipper, Cassiopeia, the Little Dipper and Orion "
        + "complete. Last night's star completed Orion.")
    #expect(!Sky(nights: 30, newestIsNew: false).spoken.contains("Last night"))
    // A new star that completes nothing says nothing more.
    #expect(!Sky(nights: 23, newestIsNew: true).spoken.contains("Last night"))
  }

  /// The names are the ones the sky sets beside its figures.
  @Test func namesAreTheSkys() {
    let spoken = Sky(nights: 100, newestIsNew: false).spoken
    for name in Sky(nights: 100, newestIsNew: false).drawing.names.map(\.text) {
      #expect(spoken.contains(name), "\(name)")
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
