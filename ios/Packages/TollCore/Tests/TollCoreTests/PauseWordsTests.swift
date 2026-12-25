import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// Each block's own pauses (D136), as said: the sheet's and the editor's words, How it works, a
/// site only a day block lists, and the reader that keeps an older build from losing them.
struct PauseWordsTests {
  let late = BlockID("late")
  let sleep = BlockID("sleep")

  /// The night and Late (10 pm to 11:30 pm, anywhere, apps 3), both on at 11 pm.
  func overlapping() -> DuskState {
    var s = setUp()
    s.blocks.append(
      Block(
        id: late, name: "Late", kind: .other, place: nil,
        schedule: .everyDay(TimeWindow(start: time(22), end: time(23, 30))), apps: Data([3])))
    run(&s, date(2026, 11, 17, 23))
    return s
  }

  func paused(_ s: inout DuskState, _ block: BlockID, at now: Date) {
    #expect(apply(.startDoor(block), &s, now) == nil)
    run(&s, now.addingTimeInterval(60), .doorStart)
  }

  /// The sheet and the editor say the block's own numbers; the night's wait stays in seconds.
  @Test func theWordsFollowTheBlock() {
    #expect(Copy.Door.question(minutes: 10) == "Pause the lock for 10 minutes?")
    #expect(Copy.Door.question(minutes: 15, block: "Study") == "Pause Study for 15 minutes?")
    #expect(
      Copy.Door.waitFirst(seconds: 60) == "You wait 60 seconds first. Cancelling costs nothing.")
    #expect(Copy.Door.waitFirst(seconds: 120).hasPrefix("You wait 2 minutes first."))
    #expect(Copy.Blocks.pausesCount(0) == "None")
    #expect(
      Copy.Door.opensUntilThen("Study", othersOn: true)
        == "Apps locked during Study are open until then. Other blocks stay on.")
  }

  /// A website only a day block lists: the screen names that block and its pause is that
  /// block's, not the night's (the review). ShieldConfig and ShieldAction match the site's token
  /// to Late's selection, so Late is the one named.
  @Test func aSiteOnlyADayBlockListsNamesThatBlock() {
    var s = overlapping()
    let shown = s.shownBlock(naming: [late])
    #expect(shown?.id == late)
    let text = ShieldText(
      state: s, block: shown, now: date(2026, 11, 17, 23), calendar: london, site: true)
    #expect(text.subtitle == "This site is locked during Late. 3 of 3 pauses left this week.")
    #expect(
      apply(.askDoor(date(2026, 11, 17, 23), block: shown?.id), &s, date(2026, 11, 17, 23)) == nil)
    #expect(apply(.startDoor(), &s, date(2026, 11, 17, 23)) == nil)
    #expect(s.door?.block == late)
  }

  /// The open sheet says other blocks stay locked only when one is on besides the paused block,
  /// and never for a pause from before D136, which lifts them all.
  @Test func theSheetSaysOthersStayOnlyWhenTheyDo() {
    var s = overlapping()
    paused(&s, late, at: date(2026, 11, 17, 23))
    #expect(PauseChoice(state: s, now: date(2026, 11, 17, 23, 2), calendar: london).othersStay)
    s.door?.block = nil
    #expect(!PauseChoice(state: s, now: date(2026, 11, 17, 23, 2), calendar: london).othersStay)
    var alone = setUp()
    run(&alone, date(2026, 11, 17, 23))
    paused(&alone, sleep, at: date(2026, 11, 17, 23))
    #expect(!PauseChoice(state: alone, now: date(2026, 11, 17, 23, 2), calendar: london).othersStay)
  }

  /// A "None" held for the night's end keeps an older build from writing over it.
  @Test func aHeldChangeOfPausesRaisesTheReader() {
    var s = overlapping()
    #expect(s.reader < 9)
    var none = s.blocks[0]
    none.pauses.weekly = 0
    #expect(apply(.saveBlock(none), &s, date(2026, 11, 17, 23)) == nil)
    #expect(s.pending[sleep] != nil)
    #expect(s.reader == 9)
  }

  /// How it works says the night's own count.
  @Test func howItWorksSaysTheNightsOwnCount() {
    let lines = Copy.Settings.howItWorksLines(.defaults, nightPauses: 5, in: london)
    #expect(lines[3].contains("You get 5 a week"))
    #expect(
      Copy.Settings.howItWorksLines(.defaults, nightPauses: 0, in: london)[3]
        == "Your night allows no pauses. You can choose some on Blocks.")
  }
}
