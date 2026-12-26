import Foundation
import Promises
import Testing

@testable import LockRules

/// Locks for hours of the day, such as studying: their own times, their own apps, and never in the
/// night's way.
struct DaytimeTests {
  @Test func gettingUpEndsTheNightAndNotADaytimeLock() throws {
    let lived = try Lived.setUp()
    lived.send(
      .saveDaytime(
        DaytimeLock(
          id: UUID(), name: "", weekdays: Set(1...7), from: .init(6, 20), to: .init(7, 30))))
    lived.use(to: try lived.date(8, 6, 30))
    #expect(lived.send(.imUp)?.refusal == nil)
    #expect(lived.isShut && lived.book.night == nil && lived.book.daytimeOn.count == 1)
    #expect(lived.send(.unlock(.urgent))?.refusal == nil && !lived.isShut)
  }

  let study = UUID()

  func daytime(_ from: TimeOfDay, _ to: TimeOfDay) -> DaytimeLock {
    DaytimeLock(id: study, name: "Study", weekdays: Set(1...7), from: from, to: to)
  }

  @Test func aDaytimeLock() throws {
    let lived = try Lived.setUp()
    lived.send(.saveDaytime(daytime(.init(9), .init(12, 30))))
    lived.use(to: try lived.date(8, 9))
    #expect(lived.isShut && lived.status.daytime.map(\.name) == ["Study"])
    #expect(lived.send(.deleteDaytime(study))?.isFromMorning == true)
    #expect(lived.send(.unlock(.fiveMinutes))?.refusal == nil)
    lived.use(to: lived.now + 60)
    #expect(!lived.isShut && lived.status.unlocksLeft == 2)
    lived.use(to: lived.now + 300)
    #expect(lived.isShut)
    lived.use(to: try lived.date(8, 12, 30))
    #expect(!lived.isShut && lived.book.daytime.isEmpty)
  }

  @Test func skippedToday() throws {
    let lived = try Lived.setUp()
    lived.send(.saveDaytime(daytime(.init(15), .init(16))))
    lived.send(.skipDaytimeToday(study))
    lived.use(to: try lived.date(7, 16, 30))
    #expect(!lived.isShut)
    lived.use(to: try lived.date(8, 15))
    #expect(lived.isShut)
  }

  @Test func theNightAndADaytimeLockTogether() throws {
    let lived = try Lived.setUp()
    lived.send(.saveDaytime(daytime(.init(6), .init(8))))
    lived.use(to: try lived.date(8, 6, 30))
    #expect(lived.status.span?.unlock == (try lived.date(8, 8)))
    #expect(lived.send(.imUp)?.refusal == nil)
    #expect(lived.isShut)
    lived.send(.unlock(.fiveMinutes))
    lived.use(to: lived.now + 60)
    #expect(!lived.isShut)
    lived.use(to: lived.now + 300)
    #expect(lived.isShut)
    lived.use(to: try lived.date(8, 8))
    #expect(!lived.isShut)
  }

  let games = AppChoice(data: Data([2]), count: 2)

  /// An app in both stays shut until both end.
  @Test func itsOwnApps() throws {
    let lived = try Lived.setUp()
    let night = lived.book.apps
    lived.send(.saveDaytime(daytime(.init(6), .init(8))))
    lived.ask(.choose(games, for: study))
    lived.use(to: try lived.date(8, 5))
    #expect(lived.phone.shut == [night])
    lived.use(to: try lived.date(8, 6, 1))
    #expect(lived.phone.shut == [night, games])
    lived.use(to: try lived.date(8, 7))
    #expect(lived.phone.shut == [games] && lived.status.apps == 2)
    lived.use(to: try lived.date(8, 8))
    #expect(lived.phone.shut.isEmpty && !lived.isShut)
  }

  @Test func newAppsWaitForTheirOwnLock() throws {
    let lived = try Lived.setUp()
    lived.send(.saveDaytime(daytime(.init(15), .init(16))))
    lived.ask(.choose(games, for: study))
    lived.use(to: try lived.date(7, 15, 30))
    let other = AppChoice(data: Data([3]), count: 3)
    #expect(lived.ask(.choose(other, for: study))?.isFromMorning == true)
    #expect(lived.phone.shut == [games])
    lived.use(to: try lived.date(7, 16))
    #expect(lived.book.ownApps(of: study) == other)
    lived.use(to: try lived.date(7, 23, 30))
    #expect(lived.ask(.choose(games, for: study))?.isFromMorning == false)
  }

  /// The night never depends on what a daytime lock has.
  @Test func appsThatAreGoneAreOnlyItsOwn() throws {
    let lived = try Lived.setUp()
    lived.send(.saveDaytime(daytime(.init(15), .init(16))))
    lived.ask(.choose(games, for: study))
    lived.phone.daytimeAppsGone = [study]
    lived.use(to: try lived.date(7, 15, 30))
    #expect(!lived.isShut && lived.broken() == nil)
    #expect(lived.book.faults.last?.kind == .appsUnreadable)
    lived.use(to: try lived.date(7, 23, 30))
    #expect(lived.isShut)
  }

  @Test func itsUnlocksAreItsOwn() throws {
    let lived = try Lived.setUp()
    lived.send(.saveDaytime(daytime(.init(15), .init(17))))
    lived.use(to: try lived.date(7, 15, 30))
    for left in [2, 1, 0] {
      lived.send(.unlock(.fiveMinutes))
      lived.use(to: lived.now + 400)
      #expect(lived.status.unlocksLeft == left)
    }
    #expect(lived.send(.unlock(.fiveMinutes))?.refusal == .noUnlocksLeft)
    lived.use(to: try lived.date(7, 23, 30))
    #expect(lived.status.unlocksLeft == 3)
  }

  // MARK: What a page shows and takes back

  @Test func aSkipIsTakenBack() throws {
    let lived = try Lived.setUp()
    lived.send(.saveDaytime(daytime(.init(15), .init(17))))
    lived.send(.skipDaytimeToday(study))
    #expect(lived.status.skippedToday == [study])
    lived.use(to: try lived.date(7, 15, 30))
    #expect(!lived.isShut)
    // In its hours it locks at once, to its own end.
    lived.send(.unskipDaytime(study))
    #expect(lived.isShut && lived.status.skippedToday.isEmpty)
    #expect(lived.status.daytime.map(\.until) == [try lived.date(7, 17)])
    // Skipped while it's on, that waits, and it can be taken back too.
    #expect(lived.send(.skipDaytimeToday(study))?.isFromMorning == true)
    #expect(lived.status.daytimeWaiting == [study])
    lived.send(.unskipDaytime(study))
    #expect(lived.isShut && lived.status.daytimeWaiting.isEmpty)
  }

  /// It reaches nothing else that was let go: not the night, and no other daytime lock.
  @Test func takingASkipBackLocksNothingElse() throws {
    let lived = try Lived.setUp()
    lived.send(.saveDaytime(daytime(.init(22), .init(23, 30))))
    lived.send(.skipDaytimeToday(study))
    lived.send(.skipTonight)
    let other = DaytimeLock(
      id: UUID(), name: "", weekdays: Set(1...7), from: .init(21), to: .init(23, 55))
    lived.use(to: try lived.date(7, 23, 35))
    lived.send(.saveDaytime(other))
    lived.send(.unskipDaytime(study))
    #expect(!lived.isShut && lived.status.skippedToday.isEmpty)
    #expect(lived.book.night == nil && lived.book.daytimeOn.isEmpty)
  }

  @Test func aSkipIsOverAtMidnight() throws {
    let lived = try Lived.setUp()
    lived.send(.saveDaytime(daytime(.init(15), .init(16))))
    lived.send(.skipDaytimeToday(study))
    lived.use(to: try lived.date(8, 0, 5))
    #expect(lived.status.skippedToday.isEmpty)
  }

  /// Its hours being over isn't a skip.
  @Test func aLockThatEndedWasntSkipped() throws {
    let lived = try Lived.setUp()
    lived.send(.saveDaytime(daytime(.init(15), .init(16))))
    lived.use(to: try lived.date(7, 16, 30))
    #expect(lived.status.skippedToday.isEmpty)
  }

  @Test func eachSaysHowManyAppsItHas() throws {
    let lived = try Lived.setUp()
    let other = DaytimeLock(
      id: UUID(), name: "", weekdays: [2], from: .init(18), to: .init(19))
    lived.send(.saveDaytime(daytime(.init(15), .init(16))))
    lived.send(.saveDaytime(other))
    lived.send(.choose(AppChoice(data: Data([9]), count: 2), for: study))
    #expect(lived.status.daytimeApps == [study: 2, other.id: lived.status.apps])
    // New ones wait while it's on.
    lived.use(to: try lived.date(7, 15, 30))
    lived.send(.choose(AppChoice(data: Data([8]), count: 4), for: study))
    #expect(lived.status.daytimeApps[study] == 2 && lived.status.daytimeWaiting == [study])
    lived.use(to: try lived.date(7, 16, 5))
    #expect(lived.status.daytimeApps[study] == 4 && lived.status.daytimeWaiting.isEmpty)
  }

  @Test func aDeletedLockComesBackWithItsApps() throws {
    let lived = try Lived.setUp()
    let own = AppChoice(data: Data([9]), count: 2)
    lived.send(.saveDaytime(daytime(.init(15), .init(16))))
    lived.send(.choose(own, for: study))
    lived.send(.deleteDaytime(study))
    #expect(lived.status.daytimeApps.isEmpty)
    lived.send(.saveDaytime(daytime(.init(15), .init(16))))
    #expect(lived.book.ownApps(of: study) == own && lived.book.deletedApps == nil)
    // Deleted during its hours, it goes when they end, and comes back as well.
    lived.use(to: try lived.date(7, 15, 30))
    lived.send(.deleteDaytime(study))
    lived.use(to: try lived.date(7, 16, 30))
    #expect(lived.book.daytime.isEmpty)
    lived.send(.saveDaytime(daytime(.init(15), .init(16))))
    #expect(lived.book.ownApps(of: study) == own)
  }

  enum Gone: CaseIterable { case noon, another, everything, accessOff }

  /// What someone deleted doesn't stay on their phone.
  @Test(arguments: Gone.allCases) func theAppsOfADeletedLockGo(how: Gone) throws {
    let lived = try Lived.setUp()
    lived.send(.saveDaytime(daytime(.init(15), .init(16))))
    lived.send(.choose(AppChoice(data: Data([9]), count: 2), for: study))
    lived.send(.deleteDaytime(study))
    #expect(lived.book.deletedApps?.until == (try lived.date(8, 12)))
    switch how {
    case .noon: lived.use(to: try lived.date(8, 12, 30))
    case .another:
      let other = UUID()
      lived.send(
        .saveDaytime(
          DaytimeLock(id: other, name: "", weekdays: [2], from: .init(18), to: .init(19))))
      lived.send(.deleteDaytime(other))
    case .everything: lived.send(.deleteEverything)
    case .accessOff:
      lived.phone.access = .off
      lived.ask(nil)
    }
    #expect(lived.book.deletedApps == nil)
  }

  @Test func awayFromItsPlaceItIsntOn() throws {
    let lived = try Lived.setUp()
    let library = SavedPlace(id: UUID(), name: "", latitude: 1, longitude: 1, meters: 100)
    lived.send(.savePlace(library))
    var lock = daytime(.init(15), .init(17))
    lock.place = library.id
    lived.send(.saveDaytime(lock))
    lived.phone.places = [library.id: true]
    lived.use(to: try lived.date(7, 15, 30))
    #expect(lived.isShut && lived.status.daytime.map(\.id) == [study])
    lived.phone.places = [library.id: false]
    lived.ask(nil, .place)
    #expect(!lived.isShut && lived.status.daytime.isEmpty)
  }
}
