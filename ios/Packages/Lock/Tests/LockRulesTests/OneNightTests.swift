import Foundation
import Promises
import StandIns
import Testing

@testable import LockRules

/// What someone chose for one night is instead of its usual lock, 11:10 pm to 7:00 am here. Once it's
/// over, that night has no other, whatever became of it.
struct OneNightTests {
  enum Missed: CaseIterable { case not, phoneOff, paused, away, noAccess }

  private func chosen(until hour: Int, _ minute: Int, day: Int = 8) throws -> Lived {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(7, 17))
    let span = Span(
      lock: try lived.date(7, 17, 40), unlock: try lived.date(day, hour, minute))
    #expect(lived.send(.tonight(span))?.refusal == nil)
    lived.use(to: try lived.date(7, 17, 20))
    return lived
  }

  /// `looks`: someone opens the app at 1:00 am, or nobody does before 4:00.
  @Test(arguments: Missed.allCases, [true, false])
  func itsHoursAreOverAndNothingLocks(missed: Missed, looks: Bool) throws {
    for endsEarly in [false, true] {
      let lived = try endsEarly ? chosen(until: 22, 0, day: 7) : chosen(until: 0, 40)
      let one = try lived.date(8, 1)
      switch missed {
      case .not: break
      case .paused: lived.send(.pause(.chosen, until: try lived.date(8, 3, 55)))
      case .noAccess: lived.phone.access = .off
      case .phoneOff: lived.skip(to: looks ? one : try lived.date(8, 4))
      case .away:
        let home = SavedPlace(
          id: UUID(), name: "", latitude: 1, longitude: 1, meters: 100, isHome: true)
        lived.send(.savePlace(home))
        lived.send(.setRules(NightRules(onlyAtHome: true)))
        lived.phone.places = [home.id: false]
        lived.ask(nil, .place)
      }
      lived.use(to: one)
      if missed == .noAccess { lived.phone.access = .allowed }
      if missed == .away { lived.phone.places = lived.phone.places.mapValues { _ in true } }
      if looks { lived.ask(nil) }
      while lived.now < (try lived.date(8, 12)) {
        lived.use(to: lived.now + 900)
        #expect(!lived.isShut, "\(missed) \(endsEarly) \(lived.now)")
      }
      lived.send(.choose(AppChoice(data: Data([1]), count: 6)))
      lived.use(to: try lived.date(8, 23, 30))
      #expect(lived.isShut && lived.broken() == nil, "the next night has its own")
    }
  }

  /// Over by 10:00 pm, and the usual time is still to come.
  @Test func theUsualLockComesOnlyWhenAskedFor() throws {
    for command in [LockCommand.useUsualTonight, .lockNow(from: .app)] {
      let lived = try chosen(until: 22, 0, day: 7)
      lived.use(to: try lived.date(7, 22, 30))
      let tomorrow = try lived.date(8, 23, 10)
      #expect(!lived.isShut && lived.status.span?.lock == tomorrow)
      #expect(lived.send(command)?.refusal == nil)
      lived.use(to: try lived.date(7, 23, 30))
      #expect(lived.isShut && lived.broken() == nil)
      lived.use(to: try lived.date(8, 7, 5))
      #expect(!lived.isShut)
    }
  }

  /// They didn't skip tonight, so nothing may say so. The lock says which hours it was instead.
  @Test func itTellsHoursThatAreOverFromASkippedNight() async throws {
    let lived = try chosen(until: 22, 0, day: 7)
    let hours = Span(lock: try lived.date(7, 17, 40), unlock: try lived.date(7, 22))
    let other = StandInLock(People.losesTrack)
    #expect(lived.calendar.timeZone == People.losesTrack.calendar.timeZone)
    let usual = UsualHours(every: .init(lock: .init(23, 10), unlock: .init(7)))
    _ = await other.send(.setUsual(usual), at: lived.now)
    _ = await other.send(.tonight(hours), at: lived.now)
    func both() -> [LockStatus] { [lived.status, other.status(at: lived.now)] }
    #expect(both().map(\.hoursOver) == [nil, nil])

    lived.use(to: try lived.date(7, 22, 30))
    #expect(both().map(\.state) == [.skipped, .skipped])
    #expect(both().map(\.hoursOver) == [hours, hours])
    let saved = try JSONEncoder().encode(lived.book)
    #expect(try JSONDecoder().decode(LockBook.self, from: saved) == lived.book)
    lived.use(to: try lived.date(8, 1))
    #expect(both().map(\.hoursOver) == [hours, hours])

    let one = Lived(copying: lived)
    one.send(.useUsualTonight)
    #expect(one.isShut && one.status.hoursOver == nil)
    lived.use(to: try lived.date(8, 7, 5))
    #expect(both().map(\.state) == [.open, .open])
    #expect(both().map(\.hoursOver) == [nil, nil])
  }

  @Test func aSkippedNightSaysNothingOfHours() throws {
    let lived = try chosen(until: 22, 0, day: 7)
    lived.send(.skipTonight)
    #expect(lived.status.state == .skipped && lived.status.hoursOver == nil)
  }

  /// Usual times moved to an hour later since, so that lock is 6 hours and 40 minutes after theirs.
  @Test(arguments: [true, false]) func movedUsualTimesBringNothingBack(skips: Bool) throws {
    let lived = try chosen(until: 19, 30, day: 7)
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(0, 20), unlock: .init(7)))))
    if skips { lived.send(.skipTonight) }
    lived.use(to: try lived.date(7, 19, 45))
    #expect(lived.status.state == .skipped)
    #expect(lived.status.next?.starts == (try lived.date(9, 0, 20)))
    while lived.now < (try lived.date(8, 12)) {
      lived.use(to: lived.now + 900)
      #expect(!lived.isShut, "\(lived.now)")
    }
  }

  /// Changing something else in those hours doesn't bring the usual lock back.
  @Test(arguments: [(7, 22, 30), (8, 0, 30)])
  func aChangeAfterwardsLocksNothing(day: Int, hour: Int, minute: Int) throws {
    let lived = try chosen(until: 22, 0, day: 7)
    let at = try lived.date(day, hour, minute)
    let commands: [LockCommand] = [
      .skipTonight, .lockLater(try lived.date(8, 23, 40)),
      .tonight(Span(lock: try lived.date(8, 22), unlock: try lived.date(9, 6))),
      .setUsual(UsualHours(every: .init(lock: .init(23, 20), unlock: .init(7, 30)))),
      .pause(.chosen, until: at + 7200),
    ]
    for command in commands {
      let one = Lived(copying: lived)
      one.use(to: at)
      one.send(command)
      while one.now < (try lived.date(8, 12)) {
        one.use(to: one.now + 900)
        #expect(!one.isShut, "\(command) \(one.now)")
      }
    }
  }

  /// The same evening again, further west: the choice was about the first.
  @Test func afterAFlightTheSecondEveningLocks() throws {
    let lived = try Lived.setUp(zone: "Asia/Tokyo")
    lived.use(to: try lived.date(7, 20))
    lived.send(.tonight(Span(lock: try lived.date(7, 22), unlock: try lived.date(8, 5))))
    lived.calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
    lived.now = try lived.date(7, 17)
    lived.ask(nil)
    lived.use(to: try lived.date(7, 23, 30))
    #expect(lived.isShut && lived.broken() == nil)
  }
}
