import Foundation
import HomePages
import Promises
import StandIns
import Testing
import Words

@testable import LockRules

/// Does each sentence say what the real lock then does?
@Suite struct RealLockBreakerTests {
  let study = UUID()

  func daytime(_ from: TimeOfDay, _ to: TimeOfDay, _ place: UUID? = nil) -> LockCommand {
    .saveDaytime(
      DaytimeLock(
        id: study, name: "Study", weekdays: Set(1...7), from: from, to: to, place: place))
  }

  // MARK: Two locks

  @Test func theyStayOpenThoughTheNextLockStarts() throws {
    let lived = try Lived.setUp()
    lived.send(daytime(.init(7), .init(8)))
    lived.use(to: try lived.date(8, 6, 57))
    lived.send(.unlock(.urgent))
    let said = lived.home.all
    lived.use(to: try lived.date(8, 7, 5))
    #expect(!(said.contains("They stay open") && lived.isShut), "\(said)")
  }

  @Test func imUpUnlocksUntilTonightThoughAnotherLockIsOn() throws {
    let lived = try Lived.setUp()
    lived.send(daytime(.init(6, 30), .init(8)))
    lived.use(to: try lived.date(8, 6, 40))
    let said = lived.home.all
    lived.tap(.choose("night", "im-up"))
    #expect(!(said.contains("Unlocks until tonight") && lived.isShut), "\(said)")
  }

  @Test func newTimesSavedInADaytimeLockStartToday() throws {
    let lived = try Lived.setUp()
    lived.send(daytime(.init(15), .init(16)))
    lived.use(to: try lived.date(8, 15, 30))
    lived.send(.setUsual(UsualHours(every: .init(lock: .init(22), unlock: .init(7)))))
    let said = lived.home.all
    lived.use(to: try lived.date(8, 22, 5))
    #expect(!(said.contains("New times start tomorrow") && lived.isShut), "\(said)")
  }

  @Test func skippingSaysOpenUntilTomorrowNightThoughADaytimeLockComes() throws {
    let lived = try Lived.setUp()
    lived.send(daytime(.init(15), .init(16)))
    lived.use(to: try lived.date(7, 20))
    let said = lived.sheet(.skipTonight).all
    lived.tap(.tap("skip-now"), on: .skipTonight)
    lived.use(to: try lived.date(8, 15, 5))
    #expect(!(said.contains("stay unlocked until tomorrow at 11:10 pm") && lived.isShut), "\(said)")
  }

  @Test func homeNamesTheNextLock() throws {
    let lived = try Lived.setUp()
    lived.send(daytime(.init(15), .init(16)))
    lived.now = try lived.date(7, 14, 30)
    let said = lived.home.all
    lived.use(to: try lived.date(7, 15, 5))
    #expect(!lived.isShut || said.contains("3:00 pm"), "\(said)")
  }

  @Test func theTonightPageLeftOpenIntoADaytimeLock() throws {
    let lived = try Lived.setUp()
    lived.send(daytime(.init(15), .init(16)))
    lived.use(to: try lived.date(7, 15, 5))
    let said = lived.sheet(.tonightWhy).all
    #expect(!said.contains("Your usual wake-up time"), "\(said)")
  }

  // MARK: Turning on again

  @Test func turnOnAndLockNowAfterImUp() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(8, 6, 20))
    lived.send(.imUp)
    lived.send(.pause(.chosen, until: nil))
    let said = lived.home.all
    lived.tap(.tap("on"))
    #expect(
      !said.contains("Turn on and lock now") || lived.isShut, "\(said) -> \(lived.status.state)")
  }

  @Test func turnOnAndLockNowInTheLastMinutes() throws {
    let lived = try Lived.setUp()
    lived.send(.pause(.chosen, until: nil))
    lived.use(to: try lived.date(8, 6, 50))
    let said = lived.home.all
    lived.tap(.tap("on"))
    #expect(
      !said.contains("Turn on and lock now") || lived.isShut, "\(said) -> \(lived.status.state)")
  }

  @Test func turnOnLocksAtOnceWithoutSayingSo() throws {
    let lived = try Lived.setUp()
    lived.send(daytime(.init(15), .init(16)))
    lived.send(.pause(.chosen, until: nil))
    lived.use(to: try lived.date(7, 15, 20))
    let said = lived.home.all
    lived.tap(.tap("on"))
    #expect(said.contains("lock now") || !lived.isShut, "\(said)")
  }

  @Test func lockAppsNowInASkippedNightsLastMinutes() throws {
    let lived = try Lived.setUp()
    lived.send(.skipTonight)
    lived.use(to: try lived.date(8, 6, 50))
    let said = lived.home.all
    lived.tap(.tap("after-all"))
    #expect(!said.contains("Lock apps now") || lived.isShut, "\(said) -> \(lived.status.state)")
  }

  // MARK: Tonight's times

  @Test(arguments: ["10", "30"]) func laterOnANightMovedByThePlan(minutes: String) throws {
    let lived = try Lived.setUp()
    lived.send(.tonight(Span(lock: try lived.date(8, 0, 50), unlock: try lived.date(8, 7))))
    let page = lived.sheet(.lockLater)
    guard page.choiceIDs.contains(minutes) else { return }
    #expect(lived.tap(.choose("later", minutes), on: .lockLater) == nil, "\(page.all)")
  }

  @Test func lockNowIsOfferedAndRefusedWhenTonightWasMovedEarlier() throws {
    let lived = try Lived.setUp()
    lived.send(.tonight(Span(lock: try lived.date(7, 22), unlock: try lived.date(8, 6))))
    lived.now = try lived.date(7, 16, 30)
    guard lived.home.buttons.contains("Lock apps now") else { return }
    // At this hour the page asks about sleeping in the day first.
    #expect(lived.tap(.choose("sleep", "yes"), on: .sleepInDay) == nil)
  }

  @Test(arguments: [0, 1, 2]) func tooEarlyToLockThoughTheLockWould(how: Int) throws {
    let lived = try Lived.setUp()
    lived.now = try lived.date(7, 22)
    switch how {
    case 0: lived.send(.skipTonight)
    case 1: lived.send(.pause(.chosen, until: nil))
    default:
      lived.send(.setUsual(UsualHours(every: .init(lock: .init(21), unlock: .init(7)))))
    }
    lived.use(to: try lived.date(7, 23, 30))
    let said = lived.sheet(.lockNow).all
    #expect(lived.send(.lockNow(from: .widget))?.refusal == nil)
    #expect(!(said.contains("too early") && lived.isShut), "\(how) \(said)")
  }

  /// Paused until it's turned on again, then a lock for tonight alone, and that one skipped.
  @Test func skippingNamesALockThatThePauseKeepsAway() throws {
    let lived = try Lived.setUp()
    lived.send(.pause(.chosen, until: nil))
    lived.now += 60
    lived.send(.lockLater(try lived.date(7, 23, 40)))
    let said = lived.sheet(.skipTonight).all
    lived.tap(.tap("skip-now"), on: .skipTonight)
    lived.use(to: try lived.date(8, 23, 30))
    #expect(!said.contains("until tomorrow at 11:10 pm") || lived.isShut, "\(said)")
  }

  @Test func anEarlyLockOverASkipNamesTomorrowsTime() throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(7, 20))
    lived.send(.skipTonight)
    lived.use(to: try lived.date(7, 22))
    lived.send(.lockNow(from: .siri))
    lived.use(to: try lived.date(7, 22, 5))
    let said = lived.sheet(.endEarly).all
    lived.tap(.choose("end", "unlock"), on: .endEarly)
    lived.use(to: try lived.date(8, 0, 5))
    #expect(!said.contains("Unlock until 11:10 pm") || lived.isShut, "\(said)")
  }

  @Test func theSettingsOnAWeekendNight() throws {
    let lived = try Lived.setUp()
    lived.send(
      .setUsual(
        UsualHours(
          weeknights: .init(lock: .init(23, 10), unlock: .init(7)),
          weekend: .init(lock: .init(1), unlock: .init(9)))))
    lived.use(to: try lived.date(11, 20))
    let said = lived.settings(PageID("night-lock")).lead?.text.plain ?? ""
    lived.use(to: try lived.date(11, 23, 30))
    #expect(!said.contains("from 11:10 pm to 7:00 am") || lived.isShut, "\(said)")
  }

  // MARK: Away

  @Test func notTonightThoughComingHomeLocks() throws {
    let lived = try Lived.setUp()
    let home = SavedPlace(
      id: UUID(), name: "", latitude: 0, longitude: 0, meters: 1, isHome: true)
    lived.send(.savePlace(home))
    lived.send(.setRules(NightRules(unlocksAWeek: 3, onlyAtHome: true)))
    lived.phone.places = [home.id: false]
    lived.use(to: try lived.date(7, 23, 30))
    let said = lived.home.all
    lived.phone.places = [home.id: true]
    lived.ask(nil, .place)
    #expect(!(said.contains("Not tonight") && lived.isShut), "\(said)")
  }

  // MARK: iPhone says no, and lost files

  @Test func wontLockTonightThoughOnlyADaytimeTimerWasRefused() throws {
    let lived = try Lived.setUp()
    lived.phone.refuses = { [study] in $0.name.contains(study.uuidString) }
    lived.send(daytime(.init(15), .init(16)))
    lived.use(to: try lived.date(7, 20))
    let said = lived.home.all
    lived.use(to: try lived.date(7, 23, 30))
    #expect(!(said.contains("won’t lock tonight") && lived.isShut), "\(said)")
  }

  enum Lost: CaseIterable { case unreadable, nowhere, gone }

  @Test(arguments: Lost.allCases) func aLostFileInTheNight(lost: Lost) throws {
    let lived = try Lived.setUp()
    lived.use(to: try lived.date(8, 1))
    lived.phone.spare = nil
    switch lost {
    case .unreadable: lived.phone.saved = .unreadable
    case .nowhere: lived.phone.saved = .nowhere
    case .gone: (lived.phone.saved, lived.phone.hadOne) = (.nothing, true)
    }
    lived.ask(nil)
    guard lived.isShut else { return }
    #expect(!lived.home.all.contains("Paused"), "\(lived.home.all)")
    let night = lived.sheet(.goodnight).all
    #expect(!night.contains("aren’t locked"), "\(night)")
    let end = lived.sheet(.endEarly).all
    #expect(!end.contains("until 1:00 am"), "\(end)")
  }

  @Test(arguments: Lost.allCases) func theWayOutOfALostFileWorks(lost: Lost) throws {
    let lived = try Lived.setUp()
    switch lost {
    case .unreadable: lived.phone.saved = .unreadable
    case .nowhere: lived.phone.saved = .nowhere
    case .gone: (lived.phone.saved, lived.phone.hadOne) = (.nothing, true)
    }
    lived.ask(nil)
    let said = lived.home.all
    guard said.contains("Choose your apps again") else { return }
    let no = lived.send(.choose(AppChoice(data: Data([1]), count: 6)))?.refusal
    #expect(no == nil, "\(said), and then \(String(describing: no))")
  }
}
