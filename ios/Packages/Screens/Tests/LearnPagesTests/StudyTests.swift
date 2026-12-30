import Foundation
import Pages
import Promises
import ScreenCheck
import StandIns
import Testing
import Words

@testable import LearnPages

@Suite struct StudyTests {
  static func rows(_ now: Snapshot) -> [Row] {
    Studies.page(.factsFrom, .init(), now).parts.flatMap { part -> [Row] in
      if case .rows(let rows) = part { rows } else { [] }
    }
  }

  @Test func nothingIsWrongWithAnySentence() {
    #expect(WordCheck.findings(in: StudyWords.self) == [])
  }

  /// A source for a sentence nobody is told would be a claim of its own.
  @Test func everySentenceIsOneTheAppSays() {
    let said = (LearnWords().lines + HelpWords().lines).map(\.phrase.text)
    for id in Study.ID.allCases {
      let says = Study(id).says
      #expect(said.contains { $0.contains(says) }, "\(says)")
      #expect(says.hasSuffix("."), "\(says)")
    }
  }

  @Test func everyRowSaysWhoWasStudiedAndOpensItsOwnStudy() {
    let now = LearnTests.at()
    var state = Studies.State()
    let rows = Self.rows(now)
    #expect(rows.map(\.id) == Study.ID.allCases.map(\.rawValue))
    var links: Set<URL> = []
    for row in rows {
      #expect(row.detail != nil, "\(row.id)")
      guard case .openLink(let link)? = Studies.tap(.tap(row.id), on: .factsFrom, &state, now).first
      else {
        Issue.record("\(row.id) opens nothing")
        continue
      }
      #expect(link.scheme == "https")
      links.insert(link)
    }
    #expect(links.count == rows.count)
  }

  /// The same sentences the other two pages keep from them.
  @Test func nobodyReadsHereWhatTheyArentToldElsewhere() {
    func hidden(_ situation: Situation) -> Set<Study.ID> {
      var now = LearnTests.at()
      now.situation = situation
      return Set(Study.ID.allCases).subtracting(Study.all(now).map(\.id))
    }
    #expect(hidden([]) == [])
    #expect(hidden(.healthCaution) == [.daylight, .earlierNight, .nightsPass, .getUp])
    for situation in [Situation.troubleSleeping, .justTheLock, .newBaby, .shifts] {
      #expect(hidden(situation) == [.earlierNight, .nightsPass])
    }
    #expect(hidden(.ill) == [.earlierNight])
    #expect(hidden(.hardTime) == [.earlierNight])
  }

  @Test func someoneWhoSleepsByDayReadsNothingAboutMornings() {
    var person = People.typedTimes
    person.asleep = TimeOfDay(9)
    person.awake = TimeOfDay(16)
    #expect(Study.all(LearnTests.at(person)).map(\.id) == [.nineHours, .getUp, .askAboutCBT])
  }

  @Test func atNightTheListWaits() {
    let since = Snapshot.standIn(at: TimeOfDay(23, 10)).now
    let night = Snapshot.standIn(
      at: TimeOfDay(1, 14), state: .locked(Locked(since: since)))
    #expect(night.lock.isNight)
    #expect(Self.rows(night).isEmpty)
    #expect(Robot(Studies.self, at: [LearnTests.at(), night]).faults == [])
  }
}
