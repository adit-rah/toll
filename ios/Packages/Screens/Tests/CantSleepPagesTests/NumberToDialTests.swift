import Foundation
import Pages
import Promises
import Testing

@testable import CantSleepPages

@Suite struct NumberToDialTests {
  @Test(arguments: [
    ("911", "911"), ("5550100", "5550100"), ("(416) 555-0100", "4165550100"),
    ("+1 416 555 0100", "+14165550100"), ("(+44) 20 7946 0958", "+442079460958"),
    ("416.555.0100", "4165550100"), (" 416\u{00A0}555\u{2011}0100 ", "4165550100"),
    // As iPhone writes one copied from elsewhere, and one in Arabic digits.
    ("\u{202A}+1 416 555 0100\u{202C}", "+14165550100"), ("٤١٦٥٥٥٠١٠٠", "4165550100"),
    ("(0)20 7946 0958", "02079460958"), ("(020) 7946 0958", "02079460958"),
    // In Italy the 0 is part of the number.
    ("+39 06 1234567", "+39061234567"),
    // From a Japanese keyboard.
    ("（０９０）１２３４－５６７８", "09012345678"), ("＋８１　９０ー１２３４ー５６７８", "+819012345678"),
    ("０３－１２３４－５６７８，，１２", "0312345678,,12"),
  ]) func anOrdinaryNumberIsDialedWhole(saved: String, dialed: String) {
    #expect(NumberToDial(saved)?.text == dialed)
  }

  @Test(arguments: [
    ("416-555-0100,,12", "4165550100,,12"), ("416-555-0100;12", "4165550100;12"),
    ("+1 416 555 0100, 1; 204", "+14165550100,1;204"),
    ("416-555-0100 ext. 12", "4165550100,12"), ("416-555-0100 Ext 12", "4165550100,12"),
    ("416-555-0100 x12", "4165550100,12"), ("416-555-0100 extension: 12", "4165550100,12"),
    ("416-555-0100, ext. 12", "4165550100,12"), ("416-555-0100,,1 ext 12", "4165550100,,1,12"),
  ]) func anExtensionComesAfterAPause(saved: String, dialed: String) {
    #expect(NumberToDial(saved)?.text == dialed)
  }

  @Test(arguments: [
    "", " ", "+", "ext. 12", ",12", "1-800-FLOWERS", "416-555-0100 ext. B", "416-555-0100 poste 12",
    "Mum 416-555-0100", "416-555-0100 or 416-555-0101", "030/123456", "+44 (0)20 7946 0958",
    "+44 (020) 7946 0958", "+49 (030) 1234567", "+81 (03) 1234-5678", "＋８１（０３）１２３４",
    "+39 (06) 1234567",
    "+44 020 7946 0958", "0044 (0)20 7946 0958",
    "416+5550100", "++14165550100", "416-555-0100p12", "416-555-0100w12", "½5550100",
    "416-555-0100\n+1 416 555 0101", "41655501004165550101",
    // iPhone won't dial these for an app.
    "*611", "#31#4165550100", "416-555-0100,12#",
  ]) func whatCantBeUnderstoodIsNeverDialed(saved: String) {
    #expect(NumberToDial(saved) == nil)
  }

  // MARK: - On the page

  let odd = SomeoneToCall(name: "Maya", number: "416-555-0100 ext. B")

  private func tap(
    _ input: PageInput, on page: PageID = .help, _ now: Snapshot
  ) -> (steps: [PageStep], page: Page) {
    var state = CantSleepFlow.State()
    let steps = CantSleepFlow.tap(input, on: page, &state, now)
    let shown: PageID = steps.contains(.go(.notCalled)) ? .notCalled : page
    return (steps, CantSleepFlow.page(shown, state, now))
  }

  @Test func theirExtensionIsDialedToo() {
    var now = night()
    now.own.callFirst = SomeoneToCall(name: "Maya", number: "416-555-0100 ext. 12")
    #expect(tap(.tap("person"), now).steps.last == .call("4165550100,12"))
  }

  /// Chosen before or picked just now. The Phone app has to be open for them to dial it there.
  @Test func atNightTheNumberIsShownAsItIsSaved() {
    var now = night()
    now.own.callFirst = odd
    now.own.justPicked = odd
    for input in [PageInput.tap("person"), .answered(.chooseContact, true)] {
      let (steps, page) = tap(input, now)
      #expect(steps == [.send(.lock(.unlockForHelp)), .go(.notCalled)])
      #expect(page.title?.text == "Use the Phone app")
      #expect(page.sentences.first?.text.contains("416-555-0100 ext. B") == true)
      #expect(page.others.map(\.id) == ["emergency", "crisis-call", "crisis-text", "choose"])
    }
  }

  @Test func aContactWithNoNumberIsSaidAndSomeoneElseCanBeChosen() {
    var now = night()
    now.own.justPicked = SomeoneToCall(name: "Sam", number: "")
    let (steps, page) = tap(.answered(.chooseContact, true), now)
    #expect(steps == [.go(.notCalled)])
    #expect(page.sentences.first?.text == "Sam has no phone number in Contacts.")
    #expect(page.others.last?.id == "choose")
    #expect(tap(.tap("choose"), on: .notCalled, now).steps == [.ask(.chooseContact)])
  }

  /// An iPad, or an iPhone that said no.
  @Test func aCallThatCantBeMadeShowsTheNumber() {
    let failed: [(PageStep, String)] = [
      (.call("911"), "Call 9-1-1 from"), (.call("+18679791111"), "Call 1-867-979-1111 from"),
      (.text("988"), "Text 9-8-8 from"), (.call("4165550100,12"), "Call 4165550100,12 from"),
    ]
    for (step, words) in failed {
      let (steps, page) = tap(.failed(step), night())
      #expect(steps == [.go(.notCalled)] && page.saysItself)
      #expect(page.sentences.first?.text.hasPrefix(words) == true, "\(words)")
      #expect(page.others.map(\.id) == ["emergency", "crisis-call", "crisis-text", "person"])
    }
    #expect(
      tap(.failed(.call("911")), night()).page.sentences.first?.voice.hasPrefix("Call 9 1 1 ")
        == true)
    // Tried again from there, and failed again: still that page, and only once.
    #expect(tap(.failed(.call("988")), on: .notCalled, night()).steps == [])
  }

  @Test(arguments: [
    ("+44 (0)20 7946 0958", "take out the 0 after +44"),
    ("+81 (03) 1234-5678", "take out the 0 after +81"),
    ("+49 030 123456", "take out the 0 after +49"),
    // Taken out here, it would be a wrong number.
    ("+39 (0)6 1234567", "write only what you’d dial"),
    ("1-800-FLOWERS", "write only what you’d dial"),
  ]) func byDayItSaysWhatToWriteInstead(saved: String, change: String) {
    let words = NotCalledPage.words.notKept(SomeoneToCall(name: "Maya", number: saved)).text
    #expect(words == "One tap can’t call \(saved). In Contacts, \(change), then choose them again.")
  }

  @Test func byDayItIsntKeptUntilItCanBeCalled() throws {
    var now = Snapshot.standIn()
    var state = CantSleepFlow.State()
    for number in [odd.number, ""] {
      now.own.justPicked = SomeoneToCall(name: "Maya", number: number)
      let steps = CantSleepFlow.tap(
        .answered(.chooseContact, true), on: .someoneToCall, &state, now)
      #expect(steps == [.go(.notCalled)])
      let page = CantSleepFlow.page(.notCalled, state, now)
      #expect(page.main?.id == "choose" && page.saysItself)
    }
    let right = SomeoneToCall(name: "Maya", number: "416-555-0100")
    now.own.justPicked = right
    let steps = CantSleepFlow.tap(.answered(.chooseContact, true), on: .notCalled, &state, now)
    let keep = try OwnCommand(HelpCommand.part, HelpCommand.callFirst(right))
    #expect(steps == [.send(.own(keep)), .back])
  }

  /// A contact that changes keeps its old number here, so the page says which one it is.
  @Test func byDayTheSavedNumberIsUnderTheName() {
    var now = Snapshot.standIn()
    now.own.callFirst = SomeoneToCall(name: "Maya", number: "416-555-0100")
    let page = CantSleepFlow.page(.someoneToCall, .init(), now)
    #expect(page.rows.map(\.name.text) == ["Maya"])
    #expect(page.rows.map { $0.detail?.text } == ["416-555-0100"])
    #expect(page.main?.label.text == "Choose someone else")
  }
}
