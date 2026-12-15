import Foundation
import Testing

@testable import TollCore

/// D146: saying when nights off start using free nights. The sheet says how many skips are left
/// when a length would go past them; Tonight says so while off once they're used up; and one
/// notification comes on the day they run out, once, in the free nights, if allowed.
struct SkipWarningTests {
  /// Set up Monday 16 November at 9 am, home and at home, not bought.
  func state() -> DuskState {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 16, 9)
    s.trial.start = date(2026, 11, 16, 9)
    s.screenTimeAllowed = true
    return s
  }

  /// Already skipped the nights of the 16th to the `count`th after it.
  func skipped(_ count: Int) -> Set<String> {
    Set(
      (0..<count).map {
        NightLedger.key(
          date(2026, 11, 16, 0).addingTimeInterval(TimeInterval($0 * 86_400)), calendar: london)
      })
  }

  // MARK: The sheet

  @Test func theSheetSaysTheSkipsLeftWhenALengthGoesPastThem() {
    var s = state()
    // The 17th, one night used and none skipped.
    var noon = date(2026, 11, 17, 12)
    func line(_ length: DuskOff.Length) -> String? {
      SkipRules.sheetLine(length, s, now: noon, calendar: london)
    }
    run(&s, noon)
    #expect(line(.tonight) == "Up to 7 nights while it's off don't count toward your free nights.")
    #expect(line(.week) == "Up to 7 nights while it's off don't count toward your free nights.")
    #expect(
      line(.untilOn)
        == "7 more nights off don't count. After that, nights off use your free nights.")
    // The 26th, with the first nights skipped: four, so six used and three skips left.
    noon = date(2026, 11, 26, 12)
    s.trial.skipped = skipped(4)
    #expect(SkipRules.left(s, now: noon, calendar: london) == 3)
    #expect(line(.tonight) == "Up to 3 nights while it's off don't count toward your free nights.")
    #expect(
      line(.week) == "3 more nights off don't count. After that, nights off use your free nights.")
    s.trial.skipped = skipped(6)
    #expect(
      line(.week) == "1 more night off doesn't count. After that, nights off use your free nights.")
    s.trial.skipped = skipped(7)
    #expect(line(.tonight) == "Nights off now use your free nights.")
    s.trial.purchased = true
    #expect(line(.untilOn) == nil)
  }

  // MARK: Tonight

  @Test func tonightSaysSoOnceTheyreUsedUp() {
    var s = state()
    s.trial.skipped = skipped(7)
    run(&s, date(2026, 11, 26, 12))
    _ = apply(.turnOff(.untilOn), &s, date(2026, 11, 26, 12))
    let home = HomeSnapshot(state: s, log: [], now: date(2026, 11, 26, 13), calendar: london)
    // Seven skipped, and the nights of the 23rd to the 25th used: four left.
    #expect(home.offNote == "Nights off now use your free nights: 4\u{00A0}left.")
    var some = state()
    some.trial.skipped = skipped(5)
    run(&some, date(2026, 11, 26, 12))
    _ = apply(.turnOff(.untilOn), &some, date(2026, 11, 26, 12))
    #expect(
      HomeSnapshot(state: some, log: [], now: date(2026, 11, 26, 13), calendar: london).offNote
        == nil)
    var on = state()
    on.trial.skipped = skipped(7)
    run(&on, date(2026, 11, 26, 12))
    #expect(
      HomeSnapshot(state: on, log: [], now: date(2026, 11, 26, 13), calendar: london).offNote
        == nil)
  }

  // MARK: The notification

  /// Off until turned on from the first day: the seventh night skipped is the 22nd's, ending on
  /// the 23rd; the notice comes at noon that day, once.
  @Test func oneNoticeOnTheDayTheyRunOut() throws {
    var s = state()
    run(&s, date(2026, 11, 16, 12))
    _ = apply(.turnOff(.untilOn), &s, date(2026, 11, 16, 12))
    run(&s, date(2026, 11, 16, 12, 1), .edit)
    let notice = try #require(
      SkipRules.notices(s, permission: .allowed, now: date(2026, 11, 16, 13), calendar: london)
        .first)
    #expect(notice.at == date(2026, 11, 23, 12))
    #expect(notice.title == "Dusk is still off")
    #expect(notice.body == "From tonight, nights off use your free nights. 7\u{00A0}left.")
    #expect(notice.identifier.hasPrefix("skips-"))
    #expect(
      WeekTurn.notices(s, now: date(2026, 11, 16, 13), calendar: london) == [notice])
    // Not without notifications allowed.
    #expect(
      SkipRules.notices(s, permission: .denied, now: date(2026, 11, 16, 13), calendar: london)
        .isEmpty)
    // Once its time has passed, it's kept as said, and never planned again.
    run(&s, date(2026, 11, 23, 13), .weekTurn)
    #expect(s.trial.warned == date(2026, 11, 23, 12))
    run(&s, date(2026, 11, 20, 13), .foreground)
    #expect(
      SkipRules.notices(s, permission: .allowed, now: date(2026, 11, 20, 13), calendar: london)
        .isEmpty)
  }

  /// A week off that ends with the skips uses no free night, so there's nothing to say; nor
  /// after the purchase.
  @Test func noNoticeWhenNothingWouldBeUsed() {
    var s = state()
    run(&s, date(2026, 11, 16, 12))
    _ = apply(.turnOff(.week), &s, date(2026, 11, 16, 12))
    #expect(
      SkipRules.notices(s, permission: .allowed, now: date(2026, 11, 16, 13), calendar: london)
        .isEmpty)
    var bought = state()
    bought.trial.purchased = true
    run(&bought, date(2026, 11, 16, 12))
    _ = apply(.turnOff(.untilOn), &bought, date(2026, 11, 16, 12))
    #expect(
      SkipRules.notices(
        bought, permission: .allowed, now: date(2026, 11, 16, 13), calendar: london
      ).isEmpty)
  }

  @Test func migratesFromEleven() {
    let json = #"{"schema":11,"minReader":10,"trial":{"start":"2026-11-16T09:00:00Z"}}"#
    let reading = DuskStore.reading(Data(json.utf8))
    #expect(reading.state.schema == DuskState.schema)
    #expect(reading.state.trial.warned == nil)
  }
}
