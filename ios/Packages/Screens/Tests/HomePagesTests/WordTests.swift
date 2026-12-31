import Testing
import Words

@testable import HomePages

@Suite struct WordTests {
  @Test func nothingIsWrongWithAnySentence() {
    // Beside "Now", with the hour of the evening on the clock over it, and VoiceOver says all of it.
    let freeTime = TonightWords().freeTimeUntil("12:05\u{a0}am").text
    let wrong = WordCheck.findings(in: TonightWords.self).filter {
      !($0.text == freeTime && $0.fault == .timeWithoutAmPm)
    }
    #expect(wrong == [])
  }
}
