import Promises
import Testing

@testable import Messages

/// The messages' times and lengths, letter for letter.
@Suite struct SpelledTests {
  @Test func aTime() {
    let said = [0, 5, 720, 750, 1265, 1439].map { Words.time(TimeOfDay(minutes: $0)) }
    #expect(said == ["midnight", "12:05 am", "noon", "12:30 pm", "9:05 pm", "11:59 pm"])
  }

  @Test func howLongSomeoneSlept() {
    let said = [45, 420, 425, 433].map(Words(appName: "App").youSlept)
    #expect(
      said == [
        "You slept 0 h 45 min.", "You slept 7 h 0 min.", "You slept 7 h 5 min.",
        "You slept 7 h 13 min.",
      ])
  }
}
