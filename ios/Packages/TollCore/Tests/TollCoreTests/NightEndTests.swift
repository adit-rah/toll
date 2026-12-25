import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// B-4 with Dusk closed (D130): a shield never outlives its night, though the morning's wakes come
/// before the first unlock, while the phone is off, or not at all.
struct NightEndTests {
  /// The block screen never claims a time gone by: a shield the morning's wakes missed reads
  /// "Locked" and "This app is locked.", with the pauses (D127, D130).
  @Test func theBlockScreenAfterTheEndIsNeutral() {
    var s = setUp()
    run(&s, date(2026, 11, 17, 23))
    // No wake since: the state still says the night is on, but its end has passed.
    let text = ShieldText(
      state: s, block: s.sleepBlock, now: date(2026, 11, 18, 9), calendar: london)
    #expect(text.title == "Locked")
    #expect(text.subtitle == "This app is locked. 3 of 3 pauses left this week.")
    #expect(text.unlocksMax == 3)
    let site = ShieldText(
      state: s, block: s.sleepBlock, now: date(2026, 11, 18, 9), calendar: london, site: true)
    #expect(site.subtitle == "This site is locked. 3 of 3 pauses left this week.")
  }
}
