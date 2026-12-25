import Foundation
import Testing

@testable import Lock
@testable import TollCore

/// When things show on Tonight (D137): the pill every free night, a label while anything is
/// locked; "Not now" final, with a note in the card's place; confirmations that fade and problems
/// that stay.
struct TonightStandardTests {
  typealias Facts = TonightBand.Facts

  func band(_ change: (inout Facts) -> Void, _ hour: Int, _ minute: Int = 0) -> [TonightBand.Item] {
    var facts = Facts()
    facts.nextLock = date(2026, 11, 17, 22)
    facts.nightEnded = true
    change(&facts)
    return TonightBand(facts, now: date(2026, 11, 17, hour, minute), calendar: london).items
  }

  // MARK: The pill

  /// Study on at 10 am locks apps: the pill still says the free night, and can't be tapped.
  @Test func thePillStaysAsALabelWhileADayBlockLocks() {
    var s = setUp()
    s.trial.start = date(2026, 11, 13, 15)
    s.places.append(libraryPlace)
    s.blocks.append(studyBlock())
    arrive(&s, libraryPlace, date(2026, 11, 17, 8))
    #expect(
      HomeSnapshot(state: s, log: [], now: date(2026, 11, 17, 8), calendar: london).pill?.opens
        == true)
    run(&s, date(2026, 11, 17, 10))
    #expect(s.isBlocking)
    let home = HomeSnapshot(state: s, log: [], now: date(2026, 11, 17, 10), calendar: london)
    #expect(home.pill?.text == "Night 5 of 7 free")
    #expect(home.pill?.opens == false)
    #expect(!home.sells)
  }

  // MARK: "Not now"

  /// Every card with "Not now" is an offer; Monday's card and the week's start answer with "OK".
  @Test func offersAreTheCardsWithNotNow() {
    let offers = TonightCard.allCases.filter(\.isOffer)
    #expect(Set(offers) == [.home, .headsUp, .gapOffer, .dawn, .beforeBed])
  }

  /// "Not now" on an offer puts it away for good: nothing about it is due again.
  @Test func notNowOnAnOfferIsFinal() {
    var s = setUp()
    s.setupFinishedAt = date(2026, 11, 10, 12)
    s.places = []
    s.blocks = [sleepBlock(place: nil)]
    #expect(HomeSnapshot.setupOffer(s) == .home)
    #expect(apply(.dismissCard(.home), &s, date(2026, 11, 17, 15)) == nil)
    #expect(HomeSnapshot.setupOffer(s) != .home)
    #expect(apply(.flow(id: "fit-sleep", version: 1, .notNow), &s, date(2026, 11, 17, 15)) == nil)
    #expect(s.flows["fit-sleep"]?.outcome == .defaulted)
  }

  /// The note takes the card's place at once, whatever the time, and last night's row stays under
  /// it. Only a problem goes before it.
  @Test func theNoteTakesTheCardsPlace() {
    #expect(band({ $0.notNowNote = true }, 15) == [.notNowNote])
    // In the gap, after Before bed's card.
    let gap = band(
      {
        $0.notNowNote = true
        $0.nightOn = true
        $0.blocking = true
      }, 22, 10)
    #expect(gap == [.notNowNote])
    #expect(
      band(
        {
          $0.notNowNote = true
          $0.lastNight = true
          $0.setup = .headsUp
        }, 9) == [.notNowNote, .lastNight])
    #expect(
      band(
        {
          $0.notNowNote = true
          $0.location = true
        }, 15) == [.location])
  }

  // MARK: Lifetimes

  /// Confirmations and the note fade on their own; problems stay until fixed, and offers, night
  /// cards and flows until answered.
  @Test func onlyConfirmationsAndTheNoteFade() {
    let fading: [TonightBand.Item] = [.headsUpOn, .dawnOn, .notNowNote]
    let staying: [TonightBand.Item] =
      [
        .screenTimeOff, .readOnly, .recovered, .missedNight, .appsLost, .location, .headsUpDenied,
        .flow(Flows.fitSleep.id), .lastNight,
      ] + TonightCard.allCases.map { .card($0) }
    #expect(fading.filter(\.fades) == fading)
    #expect(staying.filter(\.fades).isEmpty)
    #expect(TollConfig.defaults.band.fadeSeconds > 0)
  }
}
