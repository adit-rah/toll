import Foundation
import Pages
import Promises
import ScreenCheck
import StandIns
import Testing

@testable import CantSleepPages

@Suite struct CantSleepFlowTests {
  typealias Flow = CantSleepFlow
  static let atNight: [PageID] = [.cantSleep, .outOfBed, .listen, .help]

  func page(_ id: PageID, _ now: Snapshot, asked: Date? = nil) -> Page {
    Flow.page(id, Flow.State(asked: asked), now)
  }

  func voice(_ command: VoiceCommand) throws -> PageStep {
    .send(.own(try OwnCommand(VoiceCommand.part, command)))
  }

  @Test func nothingIsWrongOnAnyPage() {
    #expect(Robot(Flow.self).faults == [])
    let careful = Moments.all.map { now in
      var now = now
      now.situation.insert(.healthCaution)
      now.own.callFirst = SomeoneToCall(name: "Maya", number: "5550100")
      now.own.justPicked = SomeoneToCall(name: "Sam", number: "5550101")
      return now
    }
    #expect(Robot(Flow.self, at: careful).faults == [])
  }

  // MARK: - No clock, no questions

  @Test(arguments: atNight, [false, true]) func nothingSaysHowLateItIs(id: PageID, caution: Bool) {
    for zone in ["America/Toronto", "Europe/Paris"] {
      let page = page(id, night(zone: zone, caution: caution))
      #expect(page.light == .awakeAtNight)
      // Only sentences and lines, which are among the words below: no time or countdown.
      for part in page.parts {
        switch part {
        case .words, .rows: break
        default: Issue.record("\(id): \(part)")
        }
      }
      for words in page.words {
        let late =
          /(?i)\b(late|early|hours?|clock|a\.?m|p\.?m|until|morning|tonight|already)\b|\d:\d/
        #expect(words.firstMatch(of: late) == nil, "\(words)")
      }
    }
  }

  @Test func theOnlyQuestionIsTheirOwn() {
    for id in Self.atNight {
      let asks = page(id, night()).words.filter { $0.contains("?") }
      #expect(Set(asks).isSubset(of: ["Can’t sleep?"]))
    }
  }

  // MARK: - The health question

  @Test func aYesTakesAwayEveryWordAboutGettingUp() {
    #expect(page(.cantSleep, night()).lead?.text.hasPrefix("Get up") == true)
    for id in Flow.pages {
      for asked in [nil, night().now] {
        for words in page(id, night(caution: true), asked: asked).words {
          let up = /(?i)get up|i’m up|out of bed|back to bed|sit somewhere/
          #expect(words.firstMatch(of: up) == nil, "\(id): \(words)")
        }
      }
    }
    #expect(page(.cantSleep, night(caution: true)).choicesIDs == ["play", "help"])
  }

  @Test func theLargestTextDrawsFewerWordsAndVoiceOverSaysThemAll() throws {
    let choices = page(.cantSleep, night())
    let getUp = try #require(choices.lead)
    let play = try #require(choices.rows.first { $0.id == "play" }?.name)
    #expect(getUp.drawn(atLargeText: true) == "Get up for a while.")
    #expect(play.drawn(atLargeText: true) == "Play something")
    for phrase in [getUp, play] {
      #expect(phrase.text.hasPrefix(phrase.drawn(atLargeText: true)))
      #expect(phrase.voice == phrase.text)
    }
  }

  // MARK: - Out of bed, and black

  @Test func theScreenCanGoBlack() {
    var state = Flow.State()
    #expect(Flow.tap(.tap("up"), on: .cantSleep, &state, night()) == [.go(.outOfBed)])
    #expect(Flow.tap(.tap("black"), on: .outOfBed, &state, night()) == [.fade])
  }

  // MARK: - Listening

  @Test func playingStartsTheVoiceAndStopEndsIt() throws {
    var state = Flow.State()
    let now = night()
    #expect(
      Flow.tap(.tap("play"), on: .cantSleep, &state, now) == [try voice(.play), .go(.listen)])
    #expect(Flow.page(.listen, state, now).choicesIDs == ["help", "stop"])
    #expect(Flow.tap(.tap("stop"), on: .listen, &state, now) == [try voice(.stop), .back])
    #expect(Flow.page(.listen, state, now).choicesIDs == ["help", "play"])
  }

  @Test func playingAgainWhileItPlaysDoesntStartItOver() {
    var state = Flow.State(asked: night().now)
    #expect(Flow.tap(.tap("play"), on: .cantSleep, &state, night(after: 60)) == [.go(.listen)])
  }

  @Test func afterTenMinutesItOffersToPlayAgain() {
    let asked = night().now
    #expect(page(.listen, night(after: 599), asked: asked).others.first?.id == "stop")
    #expect(page(.listen, night(after: 600), asked: asked).others.first?.id == "play")
  }

  @Test func theVoiceItselfKnowsBest() {
    // Its 10 minutes began later than this page's own.
    var now = night(after: 700)
    var listening = Listening(.food, at: night(after: 300).now, in: now.calendar)
    listening.interrupted(at: night(after: 600).now)
    listening.resumed(at: night(after: 630).now, goesOn: true)
    now.own[.listening] = listening
    #expect(page(.listen, now, asked: night().now).others.first?.id == "stop")
    // Something took the speaker for longer than a minute.
    listening.interrupted(at: night(after: 639).now)
    now.own[.listening] = listening
    #expect(page(.listen, now).others.first?.id == "play")
    listening.stop()
    now.own[.listening] = listening
    #expect(page(.listen, now).others.first?.id == "play")
  }

  @Test func theVoiceStopsBeforeACallForHelp() throws {
    var state = Flow.State(asked: night().now)
    #expect(
      Flow.tap(.tap("help"), on: .listen, &state, night(after: 5))
        == [try voice(.stop), .go(.help)])
  }

  // MARK: - What the voice names, by day

  @Test func theTopicIsChosenByDayAndNothingIsAskedAtNight() throws {
    let day = Snapshot.standIn(at: TimeOfDay(18, 20))
    var state = Flow.State()
    #expect(Flow.tap(.choose("topic", "gardens"), on: .whatTheVoiceNames, &state, day) == [])
    #expect(
      Flow.tap(.tap("save"), on: .whatTheVoiceNames, &state, day)
        == [try voice(.name(.gardens)), .back])
    #expect(page(.whatTheVoiceNames, day).parts.count == 1)
    #expect(page(.whatTheVoiceNames, night()).parts.isEmpty)
  }
}
