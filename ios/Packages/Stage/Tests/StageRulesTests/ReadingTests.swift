import Pages
import Promises
import Testing
import Words

@testable import StageRules

@Suite struct ReadingTests {
  /// The home screen in the VoiceOver picture, in the picture's order.
  @Test func homeIsReadFromTheTopAsThePictureSays() {
    let lockPhrase = Phrase("Lock apps now", spoken: "Lock apps now. They unlock at 7:00 am.")
    let home = page(
      .home,
      parts: [
        .bigTime(
          above: word("Apps lock at"), value: word("11:10 pm"), below: word("Until 7:00 am"),
          locked: false, opens: nil),
        .heading(word("Coming up")),
        .rows([
          Row("free", time: word("9:30 pm"), word("Free time"), detail: word("Until 10:30 pm"))
        ]),
      ], main: PageButton("lock", lockPhrase, .main), tab: .tonight)
    let said = Reading.page(home, .of(home, .evening, .large))
    #expect(said[0] == Spoken("Apps lock at 11:10 pm, Until 7:00 am", [.header]))
    #expect(said[1] == Spoken("Coming up", [.header]))
    #expect(said[2] == Spoken("9:30 pm, Free time, Until 10:30 pm", [.button]))
    #expect(said[3] == Spoken("Lock apps now. They unlock at 7:00 am.", [.button]))
    #expect(said[4] == Spoken("Tonight", [.button, .selected]))
    #expect(said.suffix(4).map(\.label) == ["Tonight", "Sleep", "Friends", "Settings"])
  }

  @Test func theWayOutComesFirstAndTheButtonsAfterTheParts() {
    let one = page(
      .list, wayOut: .back, parts: [choices(["Yes", "No"], chosen: ["No"])],
      main: lockButton)
    let said = Reading.page(one, .of(one, .evening, .large))
    #expect(said.map(\.label) == ["Back", "Yes", "No", "Lock apps now"])
    #expect(said[2].traits == [.button, .selected])
  }

  @Test func aLockWithItsAppsIsOneThing() {
    let lock = Row(
      "n", word("Night"), detail: word("11:10 pm to 7:00 am"), below: .apps(shown: 6))
    #expect(Reading.row(lock) == Spoken("Night, 11:10 pm to 7:00 am, Apps 6", [.button]))
  }

  @Test func everythingThatCanBeTappedCanBeReached() {
    let parts: [Part] = [
      .rows([Row("a", word("A"), end: .toggle(true)), Row("b", word("B"), end: .nothing(nil))]),
      .bigTime(above: word("T"), value: word("1"), below: nil, locked: false, opens: "t"),
      .button(PageButton("x", word("X"))),
      .undo(id: "u", word("Undo"), until: .distantFuture),
    ]
    let one = page(.list, parts: parts)
    let labels = Reading.page(one, .of(one, .evening, .large)).map(\.label)
    #expect(labels == ["A", "B", "T 1", "X", "Undo"])
  }

  @Test func theStagesOwnWordsPassTheCheck() {
    #expect(WordCheck.findings(in: StageWords.self).isEmpty)
  }
}
