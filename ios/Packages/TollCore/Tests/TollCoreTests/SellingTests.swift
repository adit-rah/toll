import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D133: the price waits for the day, and a block whose apps can't be read back says so.
struct SellingTests {
  func snapshot(_ state: DuskState, _ now: Date, appsLost: Set<BlockID> = []) -> HomeSnapshot {
    HomeSnapshot(state: state, log: [], now: now, calendar: london, appsLost: appsLost)
  }

  /// Off after the free nights, nothing blocks, yet inside the night's hours the price waits for
  /// the morning; the way to buy stays.
  @Test func thePriceWaitsOutTheNight() {
    var s = setUp()
    s.trial.start = date(2026, 11, 1, 12)
    run(&s, date(2026, 11, 17, 15))
    #expect(snapshot(s, date(2026, 11, 17, 15)).sells)
    run(&s, date(2026, 11, 17, 23))
    #expect(!s.isBlocking)
    let night = snapshot(s, date(2026, 11, 17, 23))
    #expect(night.hero == .off(.freeNights(today: false)))
    #expect(!night.sells)
    #expect(!Selling.allowed(s, now: date(2026, 11, 18, 6, 30), calendar: london))
    #expect(Selling.allowed(s, now: date(2026, 11, 18, 7, 30), calendar: london))
  }

  /// During the free nights: nothing while blocked (D33), nor in the night's hours away from home.
  @Test func noPriceWhileAnythingBlocks() {
    var s = setUp()
    s.trial.start = date(2026, 11, 13, 15)
    #expect(snapshot(s, date(2026, 11, 17, 15)).sells)
    run(&s, date(2026, 11, 17, 23))
    #expect(s.isBlocking)
    #expect(!snapshot(s, date(2026, 11, 17, 23)).sells)
    var away = setUp(home: false)
    away.trial.start = date(2026, 11, 13, 15)
    let night = snapshot(away, date(2026, 11, 17, 23))
    #expect(!night.sells)
    // Still the free night it is, as a label (D137).
    #expect(night.pill?.opens == false)
  }

  @Test func onlyAStoredCountWithNothingReadIsLost() {
    var block = sleepBlock()
    #expect(block.appsLost(read: 0))
    #expect(!block.appsLost(read: 4))
    block.appCount = 0
    block.categoryCount = 2
    #expect(block.appsLost(read: 0))
    // Counts from before they were kept are 0: nothing to compare.
    block.categoryCount = 0
    #expect(!block.appsLost(read: 0))
  }

  /// A night whose apps can't be read back is a problem on Tonight, at any hour, and its row on
  /// Blocks says to choose them again; another block's row too.
  @Test func lostAppsAreSaidOnTonightAndBlocks() {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 13, 20)
    s.blocks.append(studyBlock())
    let lost: Set<BlockID> = [BlockID("sleep"), BlockID("study")]
    for hour in [8, 15, 23] {
      let home = snapshot(s, date(2026, 11, 17, hour), appsLost: lost)
      #expect(home.appsLost)
      #expect(home.band.card == .appsLost)
    }
    #expect(TonightBand.Item.appsLost.kind == .problem)
    #expect(!snapshot(s, date(2026, 11, 17, 15), appsLost: [BlockID("study")]).appsLost)
    let blocks = BlocksSnapshot(
      state: s, now: date(2026, 11, 17, 15), calendar: london, appsLost: lost)
    #expect(blocks.night?.facts.first == .init(.apps, Copy.Blocks.appsLost))
    #expect(blocks.night?.facts.filter { $0.kind == .apps }.count == 1)
    #expect(blocks.others.first?.facts.first == .init(.apps, Copy.Blocks.appsLost))
    let fine = BlocksSnapshot(state: s, now: date(2026, 11, 17, 15), calendar: london)
    #expect(fine.night?.facts.first?.text != Copy.Blocks.appsLost)
  }

  /// A night recovered without its apps keeps its own words (#140); the two never both show.
  @Test func aRecoveredNightKeepsItsOwnNote() {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 13, 20)
    s.recoveredAt = date(2026, 11, 17, 8)
    s.blocks[0].apps = nil
    let home = snapshot(s, date(2026, 11, 17, 15), appsLost: [BlockID("sleep")])
    #expect(home.recovered)
    #expect(!home.appsLost)
    #expect(home.band.card == .recovered)
  }
}
