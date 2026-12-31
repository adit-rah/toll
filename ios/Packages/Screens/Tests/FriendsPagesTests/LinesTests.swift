import Foundation
import Pages
import Promises
import Testing

@testable import FriendsPages

/// What the lines and blocks of Friends do: the one tap that wishes everyone goodnight, what stands
/// under a window, and the button that calls for help.
@Suite struct LinesTests {
  func everyone(_ page: Page) -> Bool { page.others.contains { $0.id == "everyone" } }

  func details(_ page: Page) -> [String?] {
    page.parts.flatMap { part -> [String?] in
      if case .friendWindows(let tiles) = part { tiles.map { $0.detail?.plain } } else { [] }
    }
  }

  @Test func oneTapSaysGoodnightToEveryoneWhoHasntHadIt() {
    let now = at(21)
    #expect(everyone(draw(.friends, now)))
    let steps = tap(.tap("everyone"), on: .friends, now)
    let sent = steps.filter {
      if case .send(.friends(.send(.goodnight, to: _))) = $0 { true } else { false }
    }
    #expect(!sent.isEmpty && sent.count == steps.count)
  }

  @Test func thereIsNoSuchBlockByMorningOrOnceAppsAreLocked() {
    #expect(!everyone(draw(.friends, at(8))))
    #expect(!everyone(draw(.friends, at(23, state: locked(from: clock(23))))))
  }

  @Test func theirGoodnightStandsUnderTheirWindowAndIsSaidOnce() {
    let page = draw(.friends, at(21) { $0.notes[id(1)] = .goodnight })
    #expect(details(page)[1] == "Said goodnight")
    #expect(!page.said.contains("Goodnight"))
    // In the morning it's a note like the others.
    let morning = draw(.friends, at(8) { $0.notes[id(1)] = .goodnight })
    #expect(details(morning)[1] != "Said goodnight")
    #expect(morning.said.contains("Goodnight"))
  }

  @Test func aWindowWithNothingSentSaysOnlyWhatTimeOfDayItIsThere() {
    #expect(details(draw(.friends, at(21))).allSatisfy { $0 != "Said goodnight" })
  }

  @Test(arguments: [
    ("America/Toronto", true), ("America/New_York", true), ("America/Iqaluit", false),
    ("Europe/Paris", false),
  ])
  func theCallButtonIsOnlyWhereThatNumberAnswers(zone: String, has: Bool) throws {
    var now = at(12)
    now.calendar.timeZone = try #require(TimeZone(identifier: zone))
    let page = draw(.stayingSafe, now)
    #expect(page.buttons.contains("Call 9-1-1") == has)
    #expect(page.said.contains("If you’re in danger now, call 9-1-1."))
    #expect(tap(.tap("911"), on: .stayingSafe, now) == (has ? [.call("911")] : []))
  }

  @Test func theWaysToReachSomeoneSayHowTheyDo() {
    let rows = draw(.stayingSafe, at(12)).parts.flatMap { part -> [Row] in
      if case .rows(let rows) = part { rows } else { [] }
    }
    let ends = Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0.end) })
    #expect(ends["us"] == .leaves(.calls))
    #expect(ends["us-text"] == .leaves(.texts))
    #expect(ends["canada"] == .leaves(.opensSite))
  }
}
