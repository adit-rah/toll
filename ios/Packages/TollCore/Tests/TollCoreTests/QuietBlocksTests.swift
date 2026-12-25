import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// Other blocks are quick to add and change (#89, #62): a kind brings a name and hours.
struct BlockDraftTests {
  func rule(_ block: Block) -> WeeklySchedule.Rule? { block.schedule.rules.first }

  @Test func eachKindStartsWithItsHours() {
    let study = BlockDraft.new(.study)
    #expect(study.name == "Study")
    #expect(study.place == nil && study.apps == nil)
    #expect(rule(study)?.window == TimeWindow(start: time(9), end: time(17)))
    #expect(rule(study)?.days == Weekday.weekdays)
    #expect(rule(BlockDraft.new(.work))?.window == TimeWindow(start: time(9), end: time(17)))
    let gym = BlockDraft.new(.gym)
    #expect(gym.name == "Gym")
    #expect(rule(gym)?.window == TimeWindow(start: time(18), end: time(19)))
    #expect(BlockDraft.new(.other).schedule.isValid)
    #expect(BlockDraft.kinds == [.study, .work, .gym, .other])
  }

  @Test func theHoursComeFromConfig() {
    var config = TollConfig.defaults
    config.blockScreens.gym = TollConfig.Hours(start: time(7), end: time(8), days: [.saturday])
    let gym = BlockDraft.new(.gym, config: config)
    #expect(rule(gym)?.window == TimeWindow(start: time(7), end: time(8)))
    #expect(rule(gym)?.days == [.saturday])
  }

  /// The defaults share one time window, so adding them doesn't use up the eight (D40).
  @Test func theDefaultsShareAWindow() {
    var s = setUp()
    s.blocks += [BlockDraft.new(.study), BlockDraft.new(.work), BlockDraft.new(.other)]
    #expect(BlockLimits(state: s).windowsUsed == 2)
  }

  @Test func changingKindKeepsWhatTheUserChose() {
    let study = BlockDraft.new(.study)
    let gym = BlockDraft.change(study, to: .gym)
    #expect(gym.kind == .gym && gym.name == "Gym" && gym.id == study.id)
    #expect(rule(gym)?.window == TimeWindow(start: time(18), end: time(19)))

    var named = BlockDraft.new(.study)
    named.name = "Library"
    named.schedule.rules[0].window.end = time(18)
    let work = BlockDraft.change(named, to: .work)
    #expect(work.kind == .work)
    #expect(work.name == "Library")
    #expect(rule(work)?.window.end == time(18))
  }

  @Test func theNightNeverChangesKind() {
    let night = sleepBlock()
    #expect(BlockDraft.change(night, to: .study) == night)
    #expect(BlockDraft.change(BlockDraft.new(.work), to: .sleep).kind == .work)
  }

  @Test func namesAreShortAndNotBlank() {
    #expect(BlockDraft.isValidName("Library"))
    #expect(!BlockDraft.isValidName(""))
    #expect(!BlockDraft.isValidName("   "))
    let long = String(repeating: "a", count: 25)
    #expect(!BlockDraft.isValidName(long))
    #expect(BlockDraft.name(long).count == 24)
    #expect(BlockDraft.isValidName(BlockDraft.name(long)))
    var padded = BlockDraft.new(.study)
    padded.name = "  Café "
    #expect(BlockDraft.finished(padded).name == "Café")
  }

  @Test func homeIsWhereTheNightIs() {
    var s = setUp()
    s.places.append(libraryPlace)
    #expect(s.isHome(homePlace.id))
    #expect(!s.isHome(libraryPlace.id))
    #expect(!s.isHome(nil))
    s.blocks[0].place = nil
    #expect(!s.isHome(homePlace.id))
  }

  @Test func theEngineRefusesABadName() {
    var s = setUp()
    var block = BlockDraft.new(.study)
    block.apps = Data([2])
    block.name = " "
    #expect(apply(.saveBlock(block), &s, date(2026, 11, 17, 12)) == .invalidName)
    block.name = String(repeating: "a", count: 25)
    #expect(apply(.saveBlock(block), &s, date(2026, 11, 17, 12)) == .invalidName)
    block.name = "Café"
    #expect(apply(.saveBlock(block), &s, date(2026, 11, 17, 12)) == nil)
    #expect(s.block(block.id)?.name == "Café")
  }
}
