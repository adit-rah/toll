import Testing

@testable import SleepRecord

struct WithinTests {
  @Test func anAnswerInTimeIsGiven() async {
    #expect(await within(.seconds(5)) { 3 } == 3)
  }

  @Test func silenceIsGivenUpOnEvenWhenItCannotBeCancelled() async {
    let answer: Int? = await within(.milliseconds(20)) {
      await withCheckedContinuation { (waiting: CheckedContinuation<Int?, Never>) in
        Task.detached {
          try? await Task.sleep(for: .seconds(2))
          waiting.resume(returning: 1)
        }
      }
    }
    #expect(answer == nil)
  }
}
