import Foundation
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
    ("(0)20 7946 0958", "02079460958"),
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
    return (steps, CantSleepFlow.page(page, state, now))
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
      #expect(steps == [.send(.lock(.unlock(.urgent)))])
      #expect(page.sentences.first?.text.contains("416-555-0100 ext. B") == true)
      #expect(page.others.contains { $0.id == "emergency" })
    }
    #expect(CantSleepFlow.page(.help, .init(), now).sentences.isEmpty)
  }

  @Test func byDayItIsntKept() {
    var now = Snapshot.standIn()
    now.own.justPicked = odd
    let (steps, page) = tap(.answered(.chooseContact, true), on: .someoneToCall, now)
    #expect(steps.isEmpty)
    #expect(page.sentences.first?.text.contains("416-555-0100 ext. B") == true)
    #expect(page.main?.id == "choose")
  }
}
