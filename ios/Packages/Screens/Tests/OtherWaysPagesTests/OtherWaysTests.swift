import Pages
import Promises
import ScreenCheck
import StandIns
import Testing
import Words

@testable import OtherWaysPages

private let now = Snapshot.standIn(People.losesTrack, at: TimeOfDay(18, 20))

private func tap(_ id: String) -> [PageStep] {
  var state = OtherWays.State()
  return OtherWays.tap(.tap(id), on: .otherWays, &state, now)
}

@Test func theWordsKeepTheRules() {
  #expect(WordCheck.findings(in: OtherWaysWords.self) == [])
}

@Test func nothingIsWrongOnAnyPage() {
  #expect(Robot(OtherWays.self).faults.sorted() == [])
}

@Test func whatShortcutsDoesOpensItsSteps() {
  #expect(tap("sleeping") == [.go(.lockWhenSleeping)])
  #expect(tap("charging") == [.go(.lockWhenCharging)])
  #expect(tap("siri").isEmpty)
}

/// Nothing on these pages locks, unlocks or changes anything.
@Test func theyOnlyExplain() {
  for id in OtherWays.pages {
    let page = OtherWays.page(id, .init(), now)
    #expect(page.main == nil && page.others.isEmpty)
  }
}
