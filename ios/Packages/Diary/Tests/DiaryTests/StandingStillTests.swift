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
  diary.note(.firstPage(after: 630, starting: 1770))
  diary.note(.firstPage(after: 210, starting: nil))
  #expect(
    diary.said == [
      "first page after 2400 ms, 1770 of them iPhone starting the app",
      "first page after 210 ms, iPhone had the app ready",
    ])
}
