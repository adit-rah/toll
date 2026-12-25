import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// D140: before the night, the line under "Apps lock at" says where and when the apps open, in
/// words; with home set and the phone away it says the night waits for home. Times read one way,
/// "5:00 pm", on Blocks as on Tonight.
struct EveningLineTests {
  func snapshot(_ s: DuskState, _ now: Date) -> HomeSnapshot {
    HomeSnapshot(state: s, log: [], now: now, calendar: london)
  }

  @Test func awayFromHomeItWaitsForHome() {
    var s = setUp(home: false)
    s.setupFinishedAt = date(2026, 11, 13, 20)
    #expect(
      snapshot(s, date(2026, 11, 17, 19, 18)).hero
        == .tonight(
          start: date(2026, 11, 17, 22, 30),
          detail: "Once you're home · apps open at 7:00\u{202F}am"))
  }

  /// The lock's end, the buffer after waking included (#144).
  @Test func itSaysTheLocksEnd() {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 13, 20)
    s.after = .growing(from: 15, to: 30)
    guard case .tonight(_, let detail) = snapshot(s, date(2026, 11, 17, 19, 18)).hero else {
      Issue.record("not the evening")
      return
    }
    #expect(detail == "At home · apps open at 7:15\u{202F}am")
  }

  @Test func blocksRowsReadWholeHoursInFull() throws {
    var s = setUp()
    s.blocks.append(studyBlock())
    s.places.append(libraryPlace)
    s.setupFinishedAt = date(2026, 11, 13, 20)
    s.trial.start = date(2026, 11, 13, 20)
    let rows = BlocksSnapshot(state: s, now: date(2026, 11, 17, 19), calendar: london)
    let study = try #require(rows.others.first { $0.name == "Study" })
    #expect(study.facts.contains { $0.text == "9:00\u{202F}am – 5:00\u{202F}pm" })
    #expect(study.stateText == "Wed 9:00\u{202F}am")
  }
}
