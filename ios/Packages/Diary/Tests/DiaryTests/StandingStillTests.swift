import Foundation
import Testing

@testable import Diary

@Test func aSlowTapIsNotedUnderIt() {
  let diary = Diary { .distantPast }
  diary.note(.stage(.page(.tonight)))
  diary.note(.stoodStill(180))
  #expect(diary.said == ["page tonight", "stood still 180 ms"])
}

@Test func theFirstPageSaysHowLongItTook() {
  let diary = Diary { .distantPast }
  diary.note(.firstPage(after: 630, Starting(1.77, isAhead: false)))
  diary.note(.firstPage(after: 210, Starting(5400, isAhead: true)))
  diary.note(.firstPage(after: 320, Starting(nil, isAhead: false)))
  #expect(
    diary.said == [
      "first page after 2400 ms, 1770 of them iPhone starting the app",
      "first page after 210 ms, iPhone had the app ready",
      "first page after 320 ms, how long iPhone took to start the app is not known",
    ])
}

/// The clock was set while the app started, or iPhone had it ready and didn't say so.
@Test(arguments: [-0.001, -3600, 20.1, 5400, .infinity, .nan])
func aTimeThatCantBeIsNotKnown(_ seconds: TimeInterval) {
  #expect(Starting(seconds, isAhead: false) == .notKnown)
  #expect(Starting(seconds, isAhead: true) == .wasAhead)
}
