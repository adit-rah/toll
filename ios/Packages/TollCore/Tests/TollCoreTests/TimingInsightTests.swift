import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// The sleep model's insight on screen (#189, #182): Your sleep states it, sooner or later, with
/// its range in the sentence and Apple Health named, or says Dusk is still learning; Tonight's
/// settled week points to it; and nothing says "because" (D138).
struct TimingInsightTests {

  static func settled(_ offset: Int) -> Timing.Hold {
    Timing.Hold(start: "2026-11-23", offset: offset, prob: 0.93, settled: true)
  }

  // MARK: Tonight

  /// One line at the default size, so the time above it doesn't move (D105, `theReasonIsShort`).
  @Test func theFoundReasonIsShort() {
    for offset in TollConfig.defaults.timing.offsets where offset != 0 {
      #expect(Copy.Timing.heldFound(offset).count <= 46)
    }
  }

  // MARK: Your sleep

  /// No sentence says "because" (D138): the insight compares weeks, and a few weeks can each hold
  /// something else that moved sleep.
  @Test func nothingSaysBecause() throws {
    let because = try CopyTermsTests.copyLiterals().filter {
      $0.1.lowercased().contains("because")
    }
    #expect(because.isEmpty, "\(because)")
  }
}
