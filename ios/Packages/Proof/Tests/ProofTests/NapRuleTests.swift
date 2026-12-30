import Foundation
import Pages
import Promises
import StandIns
import Testing

@testable import Proof

/// The rule that lets a page offer a nap after a clear no to the health question.
struct NapRuleTests {
  /// Someone with trouble sleeping is never offered a nap, whatever they said to the health question.
  @Test(arguments: [HealthAnswer.notAsked, .clear])
  func aNapForSomeoneWithTroubleSleepingIsCaught(_ answer: HealthAnswer) {
    var person = People.losesTrack
    person.situation = .troubleSleeping
    var now = Snapshot.standIn(person, at: .init(13, 20))
    now.facts[.healthAnswer] = Fact(answer, source: .told, asOf: now.now)
    let page = Page(
      PageID("made-up.nap"), .above, wayOut: .close, title: Phrase("Take a nap?"),
      main: PageButton("done", Phrase("OK"), .main))
    #expect(!look(page, now).isEmpty)
  }

  @Test func tappingIntoANapIsCaughtTooAndTheDrivingLineIsNot() {
    var person = People.losesTrack
    person.situation = .troubleSleeping
    var now = Snapshot.standIn(person, at: .init(13, 20))
    now.facts[.healthAnswer] = Fact(.clear, source: .told, asOf: now.now)
    #expect(healthForbids(.evening(.nap(minutes: 20)), now))
    let page = Page(
      PageID("made-up.driving"), .list, wayOut: .close, title: Phrase("Today"),
      parts: [.words(Phrase("Coffee and naps don’t replace sleep."))])
    #expect(healthWords(page, now) == [])
  }
}
