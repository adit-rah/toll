import Foundation
import Promises
import StandIns
import Testing

@testable import Messages

/// A damaged entry in what's been said must never make the app say more.
struct LostTests {
  private let everySwitch = Set(Recipe.OffSwitch.allCases).subtracting([.onlyiPhone])

  private func read(_ json: String) throws -> History {
    try JSONDecoder().decode(History.self, from: Data(json.utf8))
  }

  /// What the home page would say through a day, apart from the lock's faults.
  private func said(_ history: History, at time: TimeOfDay) -> [String] {
    let messenger = messenger(history)
    let context = messenger.context(rich(time))
    return Recipe.all.compactMap { messenger.approved($0, context)?.message }
      .filter { Messenger.takesFewer($0.topics) }.map(\.id)
  }

  @Test func aWholeFileAndAnOlderOneLoseNothing() throws {
    var history = History()
    history.off = [.cards]
    history.record(shown: "coffee-card", at: rich(.init(9)).now)
    let again = try JSONDecoder().decode(History.self, from: JSONEncoder().encode(history))
    #expect(again == history)
    #expect(try read("{}") == History())
    #expect(try read(#"{"today": null, "quietUntil": null}"#) == History())
  }

  @Test(arguments: [#"{"off": ["cards", 5]}"#, #"{"off": ["gone"]}"#, #"{"off": 3}"#])
  func aLostSwitchIsOffUntilTheyTurnItOn(json: String) throws {
    var history = try read(json)
    #expect(history.off == everySwitch)
    history.turn(.cards, on: true)
    #expect(history.off == everySwitch.subtracting([.cards]))
  }

  @Test func aLostKindIsStoppedUntilTheyTurnItsSwitchOn() throws {
    var history = try read(#"{"kinds": {"coffee-card": {"fewer": "two"}, "gone": 4}}"#)
    #expect(history.stopped == ["coffee-card"])
    #expect(history.off == [])
    history.turn(.cards, on: false)
    history.turn(.cards, on: true)
    #expect(history.stopped == [])
  }

  @Test func allKindsLostTurnsEverythingOff() throws {
    #expect(try read(#"{"kinds": [1]}"#).off == everySwitch)
  }

  @Test(arguments: [
    #"{"held": {"coffee-card": "x"}}"#, #"{"sent": [7]}"#, #"{"sent": 7}"#, #"{"today": 7}"#,
    #"{"quietUntil": "x"}"#,
  ])
  func nothingMoreIsSaidThatDay(json: String) throws {
    var history = try read(json)
    for time: TimeOfDay in [.init(9), .init(19), .init(23, 30), .init(2)] {
      #expect(said(history, at: time) == [], "before settling, \(time)")
    }
    // It's remembered until there's a time to count from, also across a save.
    history = try JSONDecoder().decode(History.self, from: JSONEncoder().encode(history))
    history.settle(at: rich(.init(9)).now, calendar: People.losesTrack.calendar)
    for time: TimeOfDay in [.init(9), .init(19), .init(23, 30), .init(2)] {
      #expect(said(history, at: time) == [], "after settling, \(time)")
    }
    history.settle(at: rich(.init(9)).now + 3 * 86_400, calendar: People.losesTrack.calendar)
    #expect(history.unsettled == nil)
  }

  @Test func theLocksFaultsAreStillSaid() throws {
    let history = try read(#"{"held": 1, "off": 1, "kinds": 1}"#)
    let messenger = messenger(history)
    let context = messenger.context(rich(.init(19), state: .broken(.accessOff)))
    #expect(Recipe.all.contains { messenger.approved($0, context) != nil })
  }

  @Test func theQuietTimesStartOver() throws {
    var history = try read(#"{"quietUntil": "x", "questionsQuietUntil": "x", "started": 1}"#)
    let now = rich(.init(9)).now
    history.settle(at: now, calendar: People.losesTrack.calendar)
    #expect(try #require(history.quietUntil) > now + 6 * 86_400)
    #expect(try #require(history.questionsQuietUntil) > now)
    #expect(history.started != nil)
  }

  @Test func aQuestionAskedOnceIsNotAskedAgain() throws {
    let history = try read(#"{"answeredQuestions": [1]}"#)
    let once = Recipe.all.filter { $0.surfaces.contains(.question) && $0.everyDays == nil }
    #expect(history.answeredQuestions == Set(once.map(\.id)))
  }

  @Test func theFriendSoundStaysOff() throws {
    #expect(try read(#"{"friendSound": "x"}"#).friendSound == false)
  }

  @Test func aFileThatCannotBeReadAtAllIsAllLost() {
    #expect(History.lost.off == everySwitch)
    #expect(said(.lost, at: .init(19)) == [])
    #expect(!History.lost.friendSound)
  }
}
