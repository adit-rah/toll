import Foundation
import Pages
import Promises
import ScreenCheck
import StandIns
import Testing
import Words

@testable import TravelPages

private func texts(_ page: Page) -> [String] {
  ([page.title, page.lead, page.main?.label] + page.others.map(\.label)).compactMap {
    $0?.text.replacingOccurrences(of: "\u{a0}", with: " ")
  }
}

private let trips: [(zone: String, place: String)] = [
  ("Asia/Tokyo", "Tokyo"), ("Europe/London", "London"), ("Europe/Paris", "Paris"),
  ("Asia/Kolkata", "Kolkata"), ("Australia/Lord_Howe", "Lord Howe"),
  ("Pacific/Auckland", "Auckland"), ("America/Los_Angeles", "Los Angeles"),
  ("Pacific/Honolulu", "Honolulu"), ("Asia/Kathmandu", "Kathmandu"),
  ("America/Argentina/Buenos_Aires", "Buenos Aires"),
]

private let january = Night(year: 2027, month: 1, day: 11)

private func drawn(_ traveller: Traveller) -> Page {
  Travel.page(.newZone, .init(), traveller.snapshot)
}

private func tap(_ id: String, _ traveller: Traveller) -> [PageStep] {
  var state = Travel.State()
  return Travel.tap(.tap(id), on: .newZone, &state, traveller.snapshot)
}

@Suite struct TripTests {
  @Test(arguments: trips)
  func theTimesComeAlongAndItIsSaidOnce(trip: (zone: String, place: String)) async throws {
    let traveller = await Traveller(start: january)
    #expect(drawn(traveller).main == nil)
    let usual = traveller.lock.usual()
    let sent = traveller.lock.sent.count
    traveller.land(in: trip.zone)
    traveller.at(january.adding(2, in: traveller.calendar), 13)
    #expect(
      texts(drawn(traveller)) == [
        "Apps now lock at 11:10 pm in \(trip.place).",
        "Your times moved with you. Sleep suggestions start again in 1 week.", "OK",
        "Change the times",
      ])
    #expect(traveller.lock.usual() == usual)
    #expect(traveller.lock.sent.count == sent)
    let steps = tap("ok", traveller)
    guard case .send(.own(let command)) = try #require(steps.first) else {
      Issue.record("that it was said is kept")
      return
    }
    let kept = traveller.own.keepZone(command)
    #expect(kept)
    #expect(drawn(traveller).main == nil)
  }

  @Test(arguments: trips)
  func nothingIsOfferedUntilSevenNightsThere(trip: (zone: String, place: String)) async {
    let traveller = await Traveller(start: january)
    traveller.land(in: trip.zone)
    for day in 1...7 {
      traveller.at(january.adding(day, in: traveller.calendar), 13)
      #expect(traveller.planner.offer(at: traveller.now) == nil, "night \(day)")
    }
    traveller.at(january.adding(9, in: traveller.calendar), 13)
    #expect(!traveller.snapshot.hasNewZoneToSay)
  }

  @Test func flyingHomeIsSaidToo() async {
    let traveller = await Traveller(start: january)
    traveller.land(in: "Asia/Tokyo")
    _ = traveller.snapshot
    traveller.land(in: People.losesTrack.timeZone)
    traveller.at(january.adding(3, in: traveller.calendar), 13)
    #expect(texts(drawn(traveller)).first == "Apps now lock at 11:10 pm in Toronto.")
  }

  @Test func changingTheTimesIsOneTap() async {
    let traveller = await Traveller(start: january)
    traveller.land(in: "Europe/Paris")
    traveller.at(january.adding(1, in: traveller.calendar), 13)
    #expect(tap("change", traveller).last == .go(.yourPlan))
  }
}

@Suite struct ClockChangeTests {
  /// Toronto's clocks go forward on Sunday, March 14, 2027.
  @Test func beforeClocksGoForwardTheLockMovesInStepsAndTheWakeUpStays() async throws {
    let traveller = await Traveller(start: Night(year: 2027, month: 3, day: 8))
    let calendar = traveller.calendar
    let offer = try #require(traveller.planner.offer(at: traveller.now))
    guard case .clocksChange = offer.change else {
      Issue.record("\(offer.change)")
      return
    }
    _ = await traveller.planner.send(.answer(offer.id, yes: true), at: traveller.now)
    var earlier: [Int] = []
    for day in 10...13 {
      let night = Night(year: 2027, month: 3, day: day)
      traveller.at(night, 13)
      await traveller.planner.settle(at: traveller.now)
      let usual = try #require(
        night.span(lock: TimeOfDay(23, 10), unlock: TimeOfDay(7), in: calendar))
      guard case .tonight(let span) = try #require(traveller.lock.sent.last) else {
        Issue.record("night \(day) was sent")
        return
      }
      earlier.append(Int(usual.lock.timeIntervalSince(span.lock) / 60))
      #expect(span.unlock == usual.unlock)
    }
    #expect(earlier == [15, 30, 45, 60])
  }

  /// And back on Sunday, November 7: nothing is offered, so no night gets shorter.
  @Test func nothingIsDoneWhenClocksGoBack() async {
    let traveller = await Traveller(start: Night(year: 2027, month: 11, day: 1))
    for day in 1...8 {
      traveller.at(Night(year: 2027, month: 11, day: day), 13)
      let offer = traveller.planner.offer(at: traveller.now)
      if case .clocksChange = offer?.change { Issue.record("offered on the \(day)th") }
      #expect(!traveller.snapshot.hasNewZoneToSay)
    }
  }
}

@Suite struct TravelCheckTests {
  @Test func theWordsKeepToTheRules() {
    #expect(WordCheck.findings(in: TravelWords.self) == [])
  }

  @Test func nothingIsWrongForAnyoneAtAnyHour() {
    #expect(Robot(Travel.self).faults.sorted() == [])
  }
}
