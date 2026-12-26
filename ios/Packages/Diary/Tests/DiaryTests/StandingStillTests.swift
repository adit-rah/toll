import Foundation
import Testing

@testable import Diary

@Test func aSlowTapIsNotedUnderIt() {
  let diary = Diary { .distantPast }
  diary.note(.stage(.page(.tonight)))
  diary.note(.stoodStill(180))
  #expect(diary.said == ["page tonight", "stood still 180 ms"])
}
