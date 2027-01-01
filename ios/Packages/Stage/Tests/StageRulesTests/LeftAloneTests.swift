import Look
import Testing

@testable import StageRules

@Suite struct LeftAloneTests {
  /// When a page is left alone that has something over it for a while, in seconds.
  private func alone(covered: Range<Double>? = nil) -> Double? {
    var (now, page) = (0.0, LeftAlone(at: 0))
    while now < 600 {
      guard let next = page.look(at: now, isCovered: covered?.contains(now) == true) else {
        return now
      }
      now += next
    }
    return nil
  }

  private let wait = Metrics.HalfAsleep.fadeAfterSeconds

  @Test func aPageNobodyTouchesIsAloneAfterItsTime() {
    #expect(alone() == wait)
  }

  /// A list of contacts looked through for a minute, or one that's closed just before the time is up.
  @Test(arguments: [5.0..<70, 0..<31, 20..<29.5, 29..<200])
  func whoeverComesBackFromASheetHasAllOfTheTimeAgain(covered: Range<Double>) throws {
    let left = try #require(alone(covered: covered))
    #expect(left > covered.upperBound + wait - 1.1 && left <= covered.upperBound + wait + 1)
  }

  @Test func whileOneIsUpThePageIsNeverAlone() {
    #expect(alone(covered: 3..<900) == nil)
  }
}
