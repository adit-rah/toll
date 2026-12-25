import Foundation
import Testing

@testable import Lock
@testable import TollCore

struct ShieldTextTests {
  @Test func sleepSaysUntilWhenAndWhy() {
    var s = setUp()
    run(&s, date(2026, 11, 17, 23))
    let text = ShieldText(
      state: s, block: s.sleepBlock, now: date(2026, 11, 17, 23), calendar: london)
    #expect(text.title.hasPrefix("Locked until 7"))
    #expect(text.subtitle == "This app is locked for the night. 3 of 3 pauses left this week.")
    #expect(text.offersDoor)
  }

  @Test func otherBlocksSayTheirNameAndPlace() {
    var s = setUp(home: false)
    s.places.append(libraryPlace)
    s.blocks.append(studyBlock())
    arrive(&s, libraryPlace, date(2026, 11, 17, 9))
    run(&s, date(2026, 11, 17, 10))
    let text = ShieldText(
      state: s, block: s.block(BlockID("study")), now: date(2026, 11, 17, 10), calendar: london)
    #expect(text.title.hasPrefix("Locked until 5"))
    #expect(text.subtitle == "This app is locked during Study. 3 of 3 pauses left this week.")
    #expect(text.kind == .study)
    #expect(text.unlocksLeft == 3 && text.unlocksMax == 3)
  }

  @Test func aWebsiteIsASite() {
    var s = setUp()
    run(&s, date(2026, 11, 17, 23))
    let text = ShieldText(
      state: s, block: s.sleepBlock, now: date(2026, 11, 17, 23), calendar: london, site: true)
    #expect(text.subtitle.hasPrefix("This site is locked for the night."))
  }

  @Test func withoutLocationNoPlaceIsClaimed() {
    var s = setUp(home: false)
    s.location = .scheduleOnly
    run(&s, date(2026, 11, 17, 23))
    #expect(
      ShieldText(state: s, block: s.sleepBlock, now: date(2026, 11, 17, 23), calendar: london)
        .subtitle
        == "This app is locked for the night. 3 of 3 pauses left this week.")
  }

  /// #218, D127: a state it couldn't read says nothing it can't stand behind: no hour, no night, no
  /// count of pauses, no dots, and the pause button still opens Dusk, which knows.
  @Test func anUnreadableStateGetsNeutralWords() {
    let text = ShieldText(state: nil, block: nil, now: date(2026, 12, 7, 16, 27), calendar: london)
    #expect(text.title == "Locked")
    #expect(text.subtitle == "This app is locked.")
    #expect(text.offersDoor)
    #expect(text.unlocksMax == 0)
    let site = ShieldText(
      state: nil, block: nil, now: date(2026, 12, 7, 16, 27), calendar: london, site: true)
    #expect(site.subtitle == "This site is locked.")
  }

  /// A shield still up with nothing on (B-4's stale block) isn't "for the night" at 4 pm.
  @Test func nothingOnGetsNeutralWordsAndTheSupply() {
    var s = setUp()
    run(&s, date(2026, 12, 7, 16, 27))
    #expect(s.activeBlocks.isEmpty)
    let text = ShieldText(
      state: s, block: s.sleepBlock, now: date(2026, 12, 7, 16, 27), calendar: london)
    #expect(text.title == "Locked")
    #expect(text.subtitle == "This app is locked. 3 of 3 pauses left this week.")
    #expect(text.kind == .sleep)
  }

  @Test func atNoneLeftNoPauseIsOfferedAndItSaysWhenTheyComeBack() {
    var s = setUp()
    run(&s, date(2026, 11, 17, 23))
    s.nightSupply.spent = 3
    let text = ShieldText(
      state: s, block: s.sleepBlock, now: date(2026, 11, 17, 23), calendar: london)
    #expect(!text.offersDoor)
    #expect(text.unlocksLeft == 0)
    #expect(
      text.subtitle == "This app is locked for the night. No pauses left. They come back Monday.")
  }
}
