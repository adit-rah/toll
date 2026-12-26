import Foundation
import Promises
import StandIns
import Testing

@testable import BadNightPages
@testable import TellUsPages

@Suite struct MayAskTests {
  private func asks(_ id: PageID, _ now: Snapshot) -> Bool {
    let page = TellUs.page(id, .init(), now)
    return page.main?.id != "done"
  }

  @Test func byDayItAsks() {
    #expect(TellUs.afterSetup(moment()) == .askInvite)
    #expect(asks(.askInvite, moment()) && asks(.askAbout, moment()))
  }

  /// Between lock and unlock, also when nothing locked, and late in the evening before any are set.
  @Test func neverAtNight() {
    var unset = moment(.init(23))
    unset.usual = nil
    let nights = [
      moment(.init(1, 14)), moment(.init(1, 14), .skipped), moment(.init(1, 14), .open), unset,
      moment(.init(15), .locked(Locked(since: .distantPast))),
    ]
    for now in nights {
      #expect(TellUs.afterSetup(now) == .tonight)
      #expect(!asks(.askInvite, now) && !asks(.askAbout, now))
    }
  }

  @Test func neverAfterABadNight() throws {
    var short = moment()
    short.facts[.lastNightMinutes] = Fact(299, source: .measured(nights: 1), asOf: short.now)
    var known = moment()
    known.situation.insert(.veryShortNight)
    var said = moment()
    said.own[.roughDay] = RoughDay(
      night: said.night.adding(-1, in: said.calendar), onHomeScreen: false,
      said: said.now.addingTimeInterval(-3600))
    for now in [short, known, said] {
      #expect(TellUs.afterSetup(now) == .tonight)
      #expect(!asks(.askInvite, now) && !asks(.askAbout, now))
      // They came to us, so they're heard.
      #expect(asks(.tellUs, now))
    }
    TellUs.tellMessages(&said)
    #expect(said.facts.value(.calledBad, at: said.now) == true)
    var fine = moment()
    TellUs.tellMessages(&fine)
    #expect(fine.facts.value(.calledBad, at: fine.now) == nil)
  }

  @Test(arguments: [Situation.newBaby, .hardTime, .shifts, .justTheLock])
  func neverSomeoneWithEnoughOnTheirMind(_ situation: Situation) {
    var now = moment()
    now.situation = situation
    #expect(TellUs.afterSetup(now) == .tonight && !asks(.askAbout, now))
  }

  /// Someone halfway through isn't stopped by what's learned meanwhile.
  @Test func whoHasBegunCanFinish() {
    var someone = Someone(.askAbout)
    someone.does(.choose("locking", "no"))
    someone.now.situation.insert(.veryShortNight)
    #expect(someone.drawn.title?.text == "What’s one thing you’d change?")
  }
}
