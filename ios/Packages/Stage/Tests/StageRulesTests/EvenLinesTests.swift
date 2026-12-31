import Testing

@testable import StageRules

/// Lines of ten points, broken where a word no longer fits, as iPhone breaks them.
private func height(_ words: [Double], _ width: Double) -> Double {
  var lines = 1.0
  var used = 0.0
  for word in words {
    if used > 0, used + word > width {
      lines += 1
      used = 0
    }
    used += word
  }
  return lines * 10
}

@Suite("Lines are about as long as each other")
struct EvenLinesTests {
  @Test("The last line isn't one short word, and there are as many lines as before")
  func even() {
    let words = [120.0, 100, 90, 30, 50]
    #expect(height(words, 345) == 20)
    let width = EvenLines.width(in: 345) { height(words, $0) }
    #expect(width == 220 && height(words, width) == 20)
  }

  @Test("Words on one line, and words asked how little room they need, are left alone")
  func leftAlone() {
    #expect(EvenLines.width(in: 345) { height([90, 60], $0) } == 345)
    #expect(EvenLines.width(in: 0) { height([90, 60], $0) } == 0)
    #expect(EvenLines.width(in: .infinity) { height([90, 60], $0) } == .infinity)
  }
}
