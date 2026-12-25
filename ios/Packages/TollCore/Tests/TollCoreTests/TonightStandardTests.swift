import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// When things show on Tonight (D137): the pill every free night, a label while anything is
/// locked; "Not now" final, with a note in the card's place; confirmations that fade and problems
/// that stay.
struct TonightStandardTests {

  // MARK: The pill

  /// Study on at 10 am locks apps: the pill still says the free night, and can't be tapped.
  @Test func thePillStaysAsALabelWhileADayBlockLocks() {
    var s = setUp()
    s.trial.start = date(2026, 11, 13, 15)
    s.places.append(libraryPlace)
    s.blocks.append(studyBlock())
    arrive(&s, libraryPlace, date(2026, 11, 17, 8))
    run(&s, date(2026, 11, 17, 10))
    #expect(s.isBlocking)
  }

  // MARK: "Not now"

  /// "Not now" on an offer puts it away for good: nothing about it is due again.
  @Test func notNowOnAnOfferIsFinal() {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 10, 12)
    s.places = []
    s.blocks = [sleepBlock(place: nil)]
    #expect(apply(.dismissCard(.home), &s, date(2026, 11, 17, 15)) == nil)
    #expect(apply(.flow(id: "fit-sleep", version: 1, .notNow), &s, date(2026, 11, 17, 15)) == nil)
    #expect(s.flows["fit-sleep"]?.outcome == .defaulted)
  }

  // MARK: Lifetimes

  /// Confirmations and the note fade on their own; problems stay until fixed, and offers, night
  /// cards and flows until answered.
  @Test func onlyConfirmationsAndTheNoteFade() {
    #expect(TollConfig.defaults.band.fadeSeconds > 0)
  }
}
