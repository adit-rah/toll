import Pages
import Promises
import Testing

@testable import StageRules

@Suite struct FeltTests {
  @Test func aTurnAndARefusalAreFeltByDayAndNothingAtNight() {
    var felt = Felt()
    felt.feel(atNight: true)
    felt.feel(isRefusal: true, atNight: true)
    #expect(felt == Felt())
    felt.feel(atNight: false)
    let once = felt
    felt.feel(atNight: false)
    #expect(once != Felt() && felt != once && !felt.isRefusal)
    felt.feel(isRefusal: true, atNight: false)
    #expect(felt.isRefusal)
  }

  @Test func buttonsAreNotFelt() {
    #expect(PageInput.toggle("a", true).isFelt && PageInput.step("a", 1).isFelt)
    #expect(!PageInput.tap("a").isFelt && !PageInput.time("t", TimeOfDay(7)).isFelt)
  }
}
