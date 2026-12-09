import Foundation
import Testing

@testable import TollCore

/// A "Use a pause" known only by its category (D140, D142): iOS hands the button a
/// category-shielded app's category alone, so only blocks keeping nothing open in it surely lock
/// it. 17 Nov 2026 is a Tuesday.
struct CategoryAskTests {
  let sleep = BlockID("sleep")

  /// The night and Study (6 pm to 11:30 pm, anywhere) both lock Social, each keeping `kept`
  /// apps open in it (0: none). At 11 pm.
  func social(night nightKeeps: Bool, study studyKeeps: Bool) -> DuskState {
    var s = setUp()
    var study = studyBlock()
    study.place = nil
    study.schedule = .everyDay(TimeWindow(start: time(18), end: time(23, 30)))
    s.blocks.append(study)
    for (index, keeps) in [(0, nightKeeps), (1, studyKeeps)] {
      s.blocks[index].categoryCount = 1
      s.blocks[index].keptOpen = keeps ? Data([9]) : nil
      s.blocks[index].keptOpenCount = keeps ? 1 : 0
    }
    run(&s, date(2026, 11, 17, 23))
    return s
  }

  /// iOS hands the button a category-shielded app's category alone (D140). Only a block keeping
  /// nothing open surely locks it; a button the screen drew for one block never goes dead.
  @Test func aCategoryOnlyAskRefusesOnlyWhenTwoSurelyLock() {
    let now = date(2026, 11, 17, 23)
    let study = BlockID("study")
    let both = [sleep, study]
    // The night keeps Instagram open, Study keeps Messenger: the screen named one of them.
    let keeping = social(night: true, study: true)
    #expect(PauseAsk(state: keeping, naming: both, categoryOnly: true, now: now) == .block(nil))
    // With the app as well, as ShieldConfig has it, two naming it is two locking it.
    #expect(PauseAsk(state: keeping, naming: both, now: now) == .lockedByMore)
    let whole = social(night: false, study: false)
    #expect(PauseAsk(state: whole, naming: both, categoryOnly: true, now: now) == .lockedByMore)
    let one = social(night: true, study: false)
    #expect(PauseAsk(state: one, naming: both, categoryOnly: true, now: now) == .block(study))
    #expect(
      PauseAsk(state: keeping, naming: [study], categoryOnly: true, now: now) == .block(study))
  }

  /// The block keeping nothing open is paused: the one still locking is asked for, never a block
  /// that doesn't name the app.
  @Test func aCategoryOnlyAskSkipsAPausedBlock() {
    var s = social(night: true, study: false)
    let study = BlockID("study")
    #expect(apply(.startDoor(study), &s, date(2026, 11, 17, 23)) == nil)
    let now = date(2026, 11, 17, 23, 2)
    run(&s, now, .doorStart)
    #expect(
      PauseAsk(state: s, naming: [sleep, study], categoryOnly: true, now: now) == .block(sleep))
  }

}
