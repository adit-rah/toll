import Foundation
import Promises
import StandIns
import Testing

@testable import LockRules

/// Nothing shuts apps in the hour of help, whatever else happens to the phone.
struct HelpBreakerTests {
  private let study = UUID()

  enum Coming: CaseIterable { case pauseEnds, skipped, shortLock, homeAndPause }

  @Test(arguments: Coming.allCases) func appsStayOpen(coming: Coming) throws {
    let lived = try Lived.setUp()
    let home = SavedPlace(
      id: UUID(), name: "", latitude: 1, longitude: 1, meters: 100, isHome: true)
    lived.send(.savePlace(home))
    switch coming {
    case .pauseEnds: lived.send(.pause(.ill, until: try lived.date(8, 1, 30)))
    case .skipped: lived.send(.skipTonight)
    case .shortLock:
      lived.send(
        .saveDaytime(
          DaytimeLock(
            id: study, name: "", weekdays: Set(1...7), from: .init(1, 5), to: .init(1, 25))))
      lived.send(.skipTonight)
    case .homeAndPause:
      lived.send(.setRules(NightRules(onlyAtHome: true)))
      lived.phone.places = [home.id: false]
      lived.send(.pause(.ill, until: try lived.date(8, 1, 30)))
    }
    lived.use(to: try lived.date(8, 1))
    #expect(!lived.isShut)
    lived.phone.places = coming == .homeAndPause ? [home.id: false] : [:]
    #expect(lived.send(.unlockForHelp)?.refusal == nil)
    let end = lived.now + 3600
    while lived.now < end - 60 {
      lived.use(to: lived.now + 60)
      if coming == .homeAndPause { lived.phone.places = [home.id: true] }
      if Int(end.timeIntervalSince(lived.now)) % 600 == 0 { lived.ask(nil) }
      #expect(!lived.isShut, "\(end.timeIntervalSince(lived.now) / 60) minutes left")
      if lived.isShut { return }
    }
  }

  /// Nothing could lock within the hour, so none was kept. Then the phone lands in the lock's hours.
  @Test func aFlightIntoTheLock() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(7, 21))
    lived.send(.unlockForHelp)
    #expect(lived.book.unlock == nil)
    lived.now += 600
    lived.calendar.timeZone = try #require(TimeZone(identifier: "Europe/London"))
    lived.ask(nil)
    #expect(lived.isShut && lived.broken() == nil)
    lived.send(.unlockForHelp)
    #expect(!lived.isShut)
  }

  /// "Lock now" can come from an automation, so it doesn't end the hour. The lock is on, and the status
  /// says that apps are open and until when.
  @Test func lockNowWaitsForTheHour() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(7, 22, 40))
    lived.send(.unlockForHelp)
    let end = lived.now + 3600
    lived.now += 60
    let answer = lived.send(.lockNow(from: .app))
    #expect(!lived.isShut && lived.book.night != nil)
    #expect(answer?.refusal == nil)
    #expect(answer?.status.state == .unlocked(.urgent, locksAgain: end))
    #expect(lived.send(.lockAgain)?.refusal == nil)
    #expect(lived.isShut)
  }

  /// From any moment of a life, with places, restarts, lost timers and refusals in the hour.
  @Test(arguments: 0..<120) func anyHour(seed: Int) throws {
    var dice = Dice(seed: UInt64(seed) &+ 300)
    var life = try MadeUpLife(2 * seed, clocksChange: seed % 3 == 0)
    try life.live(nights: 2)
    let lived = life.lived
    guard lived.phone.access == .allowed else { return }
    if Bool.random(using: &dice) { lived.send(.setRules(NightRules(onlyAtHome: true))) }
    let past = lived.now
    #expect(lived.send(.unlockForHelp)?.refusal == nil)
    let end = lived.now + 3600
    var story: [String] = []
    while lived.now < end - 61 {
      lived.now += 60
      lived.phone.ticks?.seconds += 60
      switch Int.random(in: 0..<40, using: &dice) {
      case 0:
        lived.phone.places = [life.home.id: Bool.random(using: &dice)]
        lived.ask(nil, .place)
        story.append("\(lived.now) \(lived.phone.places.values)")
      case 1: lived.phone.ticks = Ticks(boot: "\(lived.now)", seconds: 0)
      case 2: lived.phone.timers = [:]
      case 3:
        let refuses = Bool.random(using: &dice)
        lived.phone.refuses = { _ in refuses }
      case 4: lived.ask(nil)
      case 5: lived.send(.unlock(.urgent))
      default: break
      }
      lived.hear()
      if end.timeIntervalSince(lived.now) > 300 {
        let isShut = lived.isShut
        #expect(!isShut, "\(seed) from \(past) at \(lived.now) \(story) \(lived.book.daytimeOn)")
        if isShut { return }
      }
    }
  }
}
