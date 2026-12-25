import Foundation
import Promises
import Testing

@testable import LockRules

/// Only "Lock now", turning the lock back on and going back to the usual times lock inside hours that
/// have begun. Everything here is tapped inside them, with apps open.
struct OnTheSpotBreakerTests {
  let apps = AppChoice(data: Data([1]), count: 6)
  let own = AppChoice(data: Data([9]), count: 1)
  let study = UUID()

  func daytime(_ from: TimeOfDay, _ to: TimeOfDay, place: UUID? = nil) -> DaytimeLock {
    DaytimeLock(id: study, name: "", weekdays: Set(1...7), from: from, to: to, place: place)
  }

  enum Way: CaseIterable { case homeDeleted, homeMoved, notOnlyAtHome }

  /// In a hotel at 1 am, where "Only at home" leaves apps open, and home or the rule is changed.
  @Test(arguments: Way.allCases) func placesAndRules(way: Way) throws {
    let lived = try Lived.setUp()
    var home = SavedPlace(id: UUID(), name: "", latitude: 0, longitude: 0, meters: 1, isHome: true)
    lived.send(.savePlace(home))
    lived.send(.setRules(NightRules(onlyAtHome: true)))
    lived.use(to: try lived.date(7, 22))
    lived.phone.places = [home.id: false]
    lived.ask(nil, .place)
    lived.phone.places = [:]
    lived.use(to: try lived.date(8, 1))
    #expect(!lived.isShut && lived.status.state == .away)
    switch way {
    case .homeDeleted: lived.send(.deletePlace(home.id))
    case .homeMoved:
      home.latitude = 5
      lived.send(.savePlace(home))
    case .notOnlyAtHome: lived.send(.setRules(NightRules(onlyAtHome: false)))
    }
    #expect(!lived.isShut, "\(way)")
  }

  /// It was for one place, they're elsewhere, and it's saved without one. Its hours are the same.
  @Test func aDaytimeLockSavedWithoutItsPlace() throws {
    let lived = try Lived.setUp()
    let desk = SavedPlace(id: UUID(), name: "", latitude: 0, longitude: 0, meters: 1, isHome: false)
    lived.send(.savePlace(desk))
    lived.send(.saveDaytime(daytime(.init(9), .init(12), place: desk.id)))
    lived.use(to: try lived.date(8, 8))
    lived.phone.places = [desk.id: false]
    lived.ask(nil, .place)
    lived.phone.places = [:]
    lived.use(to: try lived.date(8, 10))
    #expect(!lived.isShut)
    lived.send(.saveDaytime(daytime(.init(9), .init(12))))
    #expect(!lived.isShut)
  }

  /// Access went and came back, so iPhone forgot what the apps stood for, and they choose them again.
  @Test func appsChosenAgain() throws {
    let lived = try Lived.setUp()
    lived.phone.access = .off
    lived.ask(nil)
    lived.phone.access = .allowed
    lived.use(to: try lived.date(8, 1))
    #expect(!lived.isShut && lived.book.needsApps)
    lived.send(.choose(apps))
    #expect(!lived.isShut)
  }

  /// The lock came along to a new iPhone, and its apps are chosen there.
  @Test func appsChosenOnANewPhone() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(7, 20))
    lived.phone.id = "a new phone"
    lived.use(to: try lived.date(8, 1))
    #expect(!lived.isShut)
    lived.send(.choose(apps))
    #expect(!lived.isShut)
  }

  /// No night's times, only a daytime lock, and the apps come last.
  @Test func aDaytimeLockAloneWaitsForItsApps() throws {
    let lived = Lived()
    try lived.go(8, 8)
    lived.begin()
    lived.send(.saveDaytime(daytime(.init(9), .init(12))))
    lived.use(to: try lived.date(8, 10))
    #expect(!lived.isShut)
    lived.send(.choose(apps))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(9, 9))
    #expect(lived.isShut)
  }

  /// Still setting up, with a daytime lock that has its own apps, and "Start" is tapped in its hours.
  @Test func startingInTheHoursOfADaytimeLockWithItsOwnApps() throws {
    let lived = Lived()
    try lived.go(8, 8)
    lived.begin()
    lived.send(.pause(.chosen, until: nil))
    lived.send(.choose(apps))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(23), unlock: .init(7)))))
    lived.send(.saveDaytime(daytime(.init(9), .init(12))))
    lived.send(.choose(own, for: study))
    lived.use(to: try lived.date(8, 10))
    lived.send(.resume)
    #expect(!lived.isShut)
  }

  /// The clock ran ten days ahead, one daytime lock ended there, and it's put right.
  @Test func aDaytimeLockStillLocksAfterTheClockIsPutRight() throws {
    let lived = try Lived.setUp()
    lived.send(.saveDaytime(daytime(.init(15), .init(16))))
    lived.now = try lived.date(17, 15, 30)
    lived.ask(nil)
    #expect(lived.isShut)
    lived.use(to: try lived.date(17, 16, 5))
    lived.now = try lived.date(7, 16, 30)
    lived.ask(nil)
    lived.use(to: try lived.date(8, 15, 30))
    #expect(lived.isShut, "\(lived.book.skippedToday)")
  }
}
