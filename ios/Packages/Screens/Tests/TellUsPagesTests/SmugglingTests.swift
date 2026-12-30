import Foundation
import Promises
import ScreenCheck
import StandIns
import Testing

@testable import TellUsPages

/// Whatever the app knows, a letter holds only what someone wrote or answered and the two versions.
/// A new line in it has to be added here too, by someone who has thought about it.
@Suite struct SmugglingTests {
  private let expected = [
    "What you wrote: Hello", "App version: 1.0.39 (42)", "iOS version: 26.5",
  ]

  /// Everyone, at every hour, with nights that locked late, sleep, answers, friends and a fault.
  private var everyone: [Snapshot] {
    (Moments.all + Moments.nights).map { now in
      var now = now
      now.own[.thisApp] = about
      now.nights = [
        NightRecord(
          night: now.night.adding(-1, in: now.calendar),
          planned: Span(
            lock: now.now.addingTimeInterval(-9 * 3600), unlock: now.now.addingTimeInterval(-3600)),
          start: .late(minutes: 14), end: .late(minutes: 9), unlocks: 3, version: 1)
      ]
      now.facts[.lastNightMinutes] = Fact(250, source: .measured(nights: 1), asOf: now.now)
      now.snag = Snag(
        app: "1", iOS: "26", phone: "iPhone18,1",
        events: [.init(.crashed, times: 2, last: now.now)])
      return now
    }
  }

  @Test func nothingTheAppKnowsGetsIn() {
    for now in everyone {
      var state = TellUs.State()
      _ = TellUs.tap(.type("words", "Hello"), on: .tellUs, &state, now)
      let steps = TellUs.tap(.failed(.fade), on: .allWeGet, &state, now)
      #expect(steps.isEmpty)
      let sent = TellUs.tap(.tap("send"), on: .allWeGet, &state, now)
      guard case .openLink(let link)? = sent.first, sent.count == 1 else {
        Issue.record("no letter at \(now.now)")
        continue
      }
      #expect(link == SentLine.email(SentLine.all(state, about), to: about.address))
      #expect(SentLine.all(state, about).map(\.text) == expected)
      #expect(
        TellUs.tap(.failed(sent[0]), on: .allWeGet, &state, now) == [.share(.report(expected))])
    }
  }

  /// Before a word is written, the page has nothing of theirs on it either.
  @Test func nothingIsFilledInForThem() {
    for now in everyone where !now.lock.isNight {
      let page = TellUs.page(.tellUs, TellUs.start(.tellUs, now), now)
      for case .field(_, let value, _, _, _) in page.parts { #expect(value.isEmpty) }
      #expect(page == TellUs.page(.tellUs, .init(), moment()))
    }
  }
}
