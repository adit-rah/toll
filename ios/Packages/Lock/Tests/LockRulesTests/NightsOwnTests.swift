import Foundation
import Promises
import Testing

@testable import LockRules

/// Whether it's the night's own lock that's on, or only a daytime one.
struct NightsOwnTests {
  private func lived(_ from: TimeOfDay, _ to: TimeOfDay) throws -> Lived {
    let lived = try Lived.setUp()
    lived.send(
      .saveDaytime(
        DaytimeLock(id: UUID(), name: "", weekdays: Set(1...7), from: from, to: to)))
    return lived
  }

  @Test func aNightAndItsUnlock() throws {
    let lived = try Lived.setUp()
    #expect(lived.status.isNightsOwn == false)
    lived.use(to: try lived.date(7, 23, 10))
    #expect(lived.status.isNightsOwn == true)
    lived.send(.unlock(.urgent))
    #expect(!lived.isShut && lived.status.isNightsOwn == true)
    lived.use(to: try lived.date(8, 7))
    #expect(lived.status.isNightsOwn == false)
  }

  /// Both are locked until 9:00 am, and look alike otherwise.
  @Test func aDaytimeLockPastASkippedNight() throws {
    for skips in [true, false] {
      let lived = try lived(.init(21), .init(9))
      if skips { lived.send(.skipTonight) }
      lived.use(to: try lived.date(8, 1))
      #expect(lived.isShut && lived.status.daytime.count == 1)
      #expect(lived.status.isNightsOwn == !skips)
    }
  }

  @Test func anEarlyNightThatADaytimeLockGoesOnAfter() throws {
    let lived = try lived(.init(21), .init(22, 30))
    let early = Span(lock: try lived.date(7, 20), unlock: try lived.date(7, 21, 45))
    #expect(lived.send(.tonight(early))?.refusal == nil)
    lived.use(to: try lived.date(7, 21, 30))
    #expect(lived.isShut && lived.status.isNightsOwn == true)
    lived.use(to: try lived.date(7, 22))
    #expect(lived.isShut && lived.status.isNightsOwn == false)
  }

  @Test func awayFromHomeOnlyTheDaytimeLockIsOn() throws {
    let lived = try lived(.init(21), .init(9))
    let home = SavedPlace(
      id: UUID(), name: "", latitude: 1, longitude: 1, meters: 100, isHome: true)
    lived.send(.savePlace(home))
    lived.send(.setRules(NightRules(onlyAtHome: true)))
    lived.phone.places = [home.id: false]
    lived.ask(nil, .place)
    lived.use(to: try lived.date(8, 1))
    #expect(lived.isShut && lived.status.isNightsOwn == false)
  }

  @Test func withoutItsFileTheLockCantTell() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(8, 1))
    lived.phone.saved = .unreadable
    #expect(lived.status.isNightsOwn == nil)
  }
}
