import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// The editor's hours say how long they are; the night's, with the minutes locked around it.
struct HoursLengthTests {
  @Test func theLengthIsSaid() {
    #expect(Copy.Blocks.length(minutes: 480) == "8\u{00A0}h")
    #expect(
      Copy.Blocks.nightLength(minutes: 510, before: 30, after: 15)
        == "8\u{00A0}h 30\u{00A0}m asleep · 30 min before sleep · 15 min after waking")
    #expect(
      Copy.Blocks.nightLength(minutes: 510, before: 0, after: 0) == "8\u{00A0}h 30\u{00A0}m asleep")
  }
}

/// A number keeps its unit on its line when a status wraps at large text (D139).
struct UnitsStayWithTheirNumbersTests {
  @Test func noLineBreaksBetweenANumberAndItsUnit() {
    for text in [
      Copy.Home.duration(2 * 3600 + 5 * 60), Copy.Home.duration(45 * 60),
      Copy.Home.duration(55 * 3600), Copy.length(minutes: 510),
    ] {
      #expect(text.range(of: #"\d [hmd]\b"#, options: .regularExpression) == nil)
    }
    #expect(Copy.Home.duration(2 * 3600 + 5 * 60) == "2\u{00A0}h 5\u{00A0}m")
  }
}
