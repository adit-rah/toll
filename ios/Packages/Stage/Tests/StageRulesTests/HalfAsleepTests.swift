import Promises
import Testing

@testable import StageRules

@Suite struct HalfAsleepTests {
  let now = moment(1, 30, state: nightState)
  let keep = PageButton("keep", word("Keep them locked"), .main)

  @Test func theUnlockPageInThePicturePasses() {
    let night = page(
      .list, wayOut: .close, parts: [choices(["It’s urgent", "5 minutes", "I can’t sleep"])],
      main: keep)
    #expect(HalfAsleep.faults(night, now) == [])
  }

  @Test func aTimeOtherThanTheLocksOwnIsAFault() {
    let span = now.lock.span
    #expect(span != nil)
    let fine = page(.whole, wayOut: .close, parts: [.words(word("It unlocks at 7:00 am."))])
    #expect(HalfAsleep.faults(fine, now) == [])
    let sum = page(.whole, wayOut: .close, parts: [.words(word("Unlocked until 1:21 am."))])
    #expect(HalfAsleep.faults(sum, now).count == 1)
  }

  @Test func workQuestionsAndFilledButtonsAreFaults() {
    let busy = page(
      .list, wayOut: .close,
      parts: [
        .steppers([]), choices(["a", "b", "c", "d"], many: true),
        .rows([Row("s", word("S"), end: .toggle(false))]),
      ])
    #expect(HalfAsleep.faults(busy, now).count == 4)
    let awake = page(.whole, wayOut: .close, main: keep, light: .awakeAtNight)
    #expect(HalfAsleep.faults(awake, now).count == 1)
    #expect(HalfAsleep.faults(page(.whole), now) == ["no way to leave it alone"])
  }
}
