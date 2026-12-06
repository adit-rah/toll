import Foundation
import Testing

@testable import TollCore

struct ShieldTextTests {
  @Test func sleepSaysUntilWhenAndWhy() {
    var s = setUp()
    run(&s, date(2026, 11, 17, 23))
    let text = ShieldText(
      state: s, block: s.sleepBlock, now: date(2026, 11, 17, 23), calendar: london)
    #expect(text.title.hasPrefix("Blocked until 7"))
    #expect(text.subtitle == "This app is blocked for the night.\n3 of 3 pauses left this week.")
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
    #expect(text.title.hasPrefix("Blocked until 5"))
    #expect(text.subtitle == "This app is blocked during Study.\n3 of 3 pauses left this week.")
    #expect(text.kind == .study)
    #expect(text.unlocksLeft == 3 && text.unlocksMax == 3)
  }

  @Test func aWebsiteIsASite() {
    var s = setUp()
    run(&s, date(2026, 11, 17, 23))
    let text = ShieldText(
      state: s, block: s.sleepBlock, now: date(2026, 11, 17, 23), calendar: london, site: true)
    #expect(text.subtitle.hasPrefix("This site is blocked for the night."))
  }

  @Test func withoutLocationNoPlaceIsClaimed() {
    var s = setUp(home: false)
    s.location = .scheduleOnly
    run(&s, date(2026, 11, 17, 23))
    #expect(
      ShieldText(state: s, block: s.sleepBlock, now: date(2026, 11, 17, 23), calendar: london)
        .subtitle
        == "This app is blocked for the night.\n3 of 3 pauses left this week.")
  }

  @Test func atNoneLeftNoPauseIsOfferedAndItSaysWhenTheyComeBack() {
    var s = setUp()
    run(&s, date(2026, 11, 17, 23))
    s.unlocks.spent = 3
    let text = ShieldText(
      state: s, block: s.sleepBlock, now: date(2026, 11, 17, 23), calendar: london)
    #expect(!text.offersDoor)
    #expect(text.unlocksLeft == 0)
    #expect(
      text.subtitle == "This app is blocked for the night.\nNo pauses left. They come back Monday.")
  }
}
