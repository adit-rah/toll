import Pages
import Promises
import Testing

@testable import StageRules

@Suite("A row with a switch")
struct SwitchRowTests {
  @Test("Is one switch to VoiceOver, with all its words", arguments: [true, false])
  func one(_ on: Bool) {
    let row = Row("r", word("Reminder"), detail: word("10 minutes before"), end: .toggle(on))
    let said = Reading.part(.rows([row]))
    #expect(said.count == 1)
    #expect(said.first?.label == "Reminder, 10 minutes before")
    #expect(said.first?.traits.contains(.toggle) == true)
  }
}
