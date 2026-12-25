import Foundation
import Promises
import StandIns
import Testing

@testable import CantSleepPages

@Suite struct VoiceTests {
  let calendar = People.losesTrack.calendar
  let start = night().now
  func at(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

  func said(_ next: Listening.Next) -> String? {
    if case .say(let thing) = next { thing } else { nil }
  }

  // MARK: - The words

  @Test func eachTopicHasEnoughForManyNightsAndNoneTwice() {
    for topic in VoiceTopic.allCases where topic != .mix {
      #expect(Things.of(topic).count == 200)
    }
    #expect(Set(Things.of(.mix)).count == 1000)
  }

  @Test(arguments: VoiceTopic.allCases) func everyThingIsOrdinary(topic: VoiceTopic) {
    let sleep = "sleep|bed|bedroom|pillow|blanket|mattress|dream|nap|night|pyjamas|sheet|dark"
    let time = "clock|watch|alarm|hour|minute|time|dial|calendar|date|late|early"
    let ill = "pill|doctor|hospital|nurse|medicine|wheelchair|crutch|bandage|needle"
    let work = "desk|office|computer|laptop|phone|email|meeting|exam|bill|money|bank|invoice"
    let fright = """
      knife|blade|gun|razor|fire|flood|storm|grave|coffin|spider|snake|shark|wasp|rat|blood|crash|\
      cliff|cave|skull|rope|noose|poison|wine|beer|whisky|lock|locked|mirror|ghost|wreck
      """
    let banned = Set("\(sleep)|\(time)|\(ill)|\(work)|\(fright)".split(separator: "|"))
    for thing in Things.of(topic) {
      #expect(thing.hasPrefix("a ") || thing.hasPrefix("an "), "\(thing)")
      #expect(thing.split(separator: " ").count <= 7, "\(thing)")
      #expect(thing.allSatisfy { $0.isLetter || $0 == " " || $0 == "’" }, "\(thing)")
      #expect(banned.isDisjoint(with: thing.split(separator: " ")), "\(thing)")
    }
  }

  // MARK: - What's said next

  @Test(arguments: VoiceTopic.allCases) func nothingIsSaidTwiceInANight(topic: VoiceTopic) {
    var dice = Dice(seed: 7)
    var kept: Listening?
    var all: [String] = []
    for play in 0..<4 {
      let from = Double(play) * 700
      var listening = Listening(topic, after: kept, at: at(from), in: calendar)
      for second in stride(from: 0, to: 600, by: VoiceNumbers.between) {
        if let thing = said(listening.next(at: at(from + second), using: &dice)) {
          all.append(thing)
        }
      }
      kept = listening
    }
    #expect(all.count == 240)
    #expect(Set(all).count == all.count)
    #expect(all.prefix(200).allSatisfy(Set(Things.of(topic)).contains))
  }

  @Test func twoThingsInARowShareNoWord() {
    var dice = Dice(seed: 3)
    var listening = Listening(.mix, at: start, in: calendar)
    for second in stride(from: 0.0, to: 600, by: 5) {
      _ = listening.next(at: at(second), using: &dice)
    }
    for (one, two) in zip(listening.said, listening.said.dropFirst()) {
      #expect(!Listening.shareAWord(one, two), "\(one), \(two)")
    }
  }

  @Test func anotherNightStartsFresh() {
    var dice = Dice(seed: 1)
    var first = Listening(.food, at: start, in: calendar)
    _ = first.next(at: start, using: &dice)
    #expect(Listening(.food, after: first, at: at(3600), in: calendar).said.count == 1)
    #expect(Listening(.food, after: first, at: at(86_400), in: calendar).said.isEmpty)
  }

  // MARK: - When it stops

  @Test func itStopsAfterTenMinutes() {
    var dice = Dice(seed: 1)
    var listening = Listening(.house, at: start, in: calendar)
    #expect(said(listening.next(at: at(599), using: &dice)) != nil)
    #expect(listening.next(at: at(600), using: &dice) == .stop)
    // A clock set back doesn't start it again.
    #expect(listening.next(at: at(10), using: &dice) == .stop)
  }

  @Test func aShortInterruptionPausesItAndItGoesOn() {
    var dice = Dice(seed: 1)
    var listening = Listening(.house, at: start, in: calendar)
    listening.interrupted(at: at(300))
    #expect(listening.next(at: at(310), using: &dice) == .wait)
    // iPhone can say it twice.
    listening.interrupted(at: at(350))
    #expect(listening.mayGoOn(at: at(359)))
    listening.resumed(at: at(359), goesOn: true)
    #expect(said(listening.next(at: at(359), using: &dice)) != nil)
  }

  @Test func whenIPhoneWontHaveItBackItStaysQuiet() {
    var listening = Listening(.house, at: start, in: calendar)
    listening.interrupted(at: at(300))
    listening.resumed(at: at(310), goesOn: false)
    #expect(listening.isOver(at: at(310)))
  }

  /// With and without a word from iPhone that the call has ended.
  @Test(arguments: [true, false]) func afterALongCallPlayGoesOnWithTheTimeLeft(told: Bool) {
    var listening = Listening(.house, at: start, in: calendar)
    listening.interrupted(at: at(60))
    #expect(!listening.isOver(at: at(119)))
    #expect(listening.isOver(at: at(120)) && !listening.mayGoOn(at: at(120)))
    if told { listening.resumed(at: at(200), goesOn: true) }
    #expect(listening.isOver(at: at(200)))
    let again = Listening(.house, after: listening, at: at(400), in: calendar)
    #expect(!again.isOver(at: at(599)))
    #expect(again.isOver(at: at(600)))
  }

  @Test func anInterruptionCountsInTheTenMinutes() {
    var listening = Listening(.house, at: start, in: calendar)
    listening.interrupted(at: at(570))
    #expect(!listening.mayGoOn(at: at(600)))
    #expect(listening.isOver(at: at(600)))
    // Tapped after they're over, it's a new 10 minutes.
    let again = Listening(.house, after: listening, at: at(700), in: calendar)
    #expect(!again.isOver(at: at(1299)))
  }

  @Test func afterStopPlayStartsItsOwnTenMinutes() {
    var listening = Listening(.house, at: start, in: calendar)
    listening.stop()
    let again = Listening(.house, after: listening, at: at(300), in: calendar)
    #expect(!again.isOver(at: at(899)))
  }

  @Test func onceStoppedACallEndingDoesntStartIt() {
    var listening = Listening(.house, at: start, in: calendar)
    listening.interrupted(at: at(60))
    listening.stop()
    listening.resumed(at: at(90), goesOn: true)
    #expect(listening.isOver(at: at(90)))
  }

  @Test func itCanBeSavedAndReadBack() throws {
    var listening = Listening(.seaside, at: start, in: calendar)
    listening.interrupted(at: at(60))
    let read = try JSONDecoder().decode(Listening.self, from: JSONEncoder().encode(listening))
    #expect(read == listening)
  }
}
