import Foundation
import Pages
import Promises
import Testing

@testable import SetupPages

/// Setup gone through again, with answers changed, pages left and things changed elsewhere meanwhile.
@Suite struct AgainBreakerTests {
  typealias Way = AgainTests.Way

  private static func open(_ phone: Phone) {
    phone.page = .setup
    phone.state = Setup.start(.setup, phone.snapshot)
  }

  /// The app was closed, and they come back by "Finish setting up".
  private static func comeBack(_ phone: Phone) async {
    phone.reopen()
    open(phone)
    await phone.tap("begin")
  }

  private static func ticked(_ page: Page, _ id: String) -> Bool {
    page.parts.contains { part in
      if case .choices(_, _, let chosen, _) = part { chosen.contains(id) } else { false }
    }
  }

  /// One page on, ticking only what isn't ticked already.
  private static func goOn(_ phone: Phone, _ way: Way) async {
    switch phone.page {
    case .sleepTimes: await phone.tap(way == .typed || way == .weekends ? "type" : "health")
    case .typeTimes:
      await phone.put(.step("asleep", 6))
      if way == .weekends { await phone.choose("weekends", "differ") }
      // Whoever sets the lock's own times stays on this page, and goes on from it.
      if phone.page == .typeTimes { await phone.tap("use") }
    case .keepsUp:
      if way == .onlyTheLock { return await phone.tap("lock-only") }
      let box: String? =
        switch way {
        case .bed: "cantStopThinking"
        case .days: "scheduleChanges"
        case .trouble: "troubleSleeping"
        default: nil
        }
      if let box, !ticked(phone.drawn, box) { await phone.choose("keeps", box) }
      await phone.tap("answered")
    case .howOften: await phone.choose("often", "often")
    case .lockTimes: await phone.tap("use")
    case .lockDays: await phone.tap("use")
    case .intoBed: await phone.tap("bed-set")
    case .whichApps: await phone.tap("keep-apps")
    default: if let main = phone.drawn.main { await phone.tap(main.id) }
    }
  }

  private static func toStart(_ phone: Phone, _ way: Way) async {
    for _ in 0..<20 where phone.page != .firstPlan { await goOn(phone, way) }
    #expect(phone.page == .firstPlan, "\(way) stopped at \(phone.page)")
  }

  /// The lock is moved in Settings while someone is halfway, and they never touch a time in setup.
  @Test func startDoesNotUndoTimesChangedInSettings() async throws {
    let phone = await AgainTests.phone()
    Self.open(phone)
    await phone.tap("begin")
    await Self.toStart(phone, .onlyTheLock)
    var own = try #require(phone.lock.usual())
    for day in own.byWeekday.keys {
      own.byWeekday[day] = .init(lock: .init(21, 30), unlock: .init(6))
    }
    _ = await phone.lock.send(.setUsual(own), at: phone.now)
    await Self.comeBack(phone)
    await Self.toStart(phone, .onlyTheLock)
    await phone.tap("start")
    #expect(phone.hours?.lock == TimeOfDay(21, 30), "\(String(describing: phone.hours))")
  }

  /// "Show me the whole plan", tapped in Settings while halfway, is their newest word.
  @Test func startDoesNotBringBackJustTheLock() async throws {
    let phone = await AgainTests.phone()
    _ = await phone.planner.send(.set(.justTheLock, true), at: phone.now)
    Self.open(phone)
    await phone.tap("begin")
    await phone.tap("health")
    await phone.tap("answered")
    phone.page = .justTheLock
    phone.state = Setup.start(.justTheLock, phone.snapshot)
    await phone.tap("whole-plan")
    #expect(!phone.snapshot.situation.contains(.justTheLock))
    await Self.comeBack(phone)
    await Self.toStart(phone, .keep)
    await phone.tap("start")
    #expect(!phone.snapshot.situation.contains(.justTheLock))
  }

  /// Unticking "trouble sleeping" holds until "Start", over a closed app too.
  @Test func anUntickedTroubleIsStillUntickedWhenTheyComeBack() async throws {
    let phone = await AgainTests.phone()
    _ = await phone.planner.send(.set(.troubleSleeping, true), at: phone.now)
    Self.open(phone)
    await phone.tap("begin")
    await phone.tap("health")
    #expect(Self.ticked(phone.drawn, "troubleSleeping"))
    await phone.choose("keeps", "troubleSleeping")
    await phone.tap("answered")
    await Self.comeBack(phone)
    await Self.toStart(phone, .keep)
    await phone.tap("start")
    #expect(!phone.snapshot.situation.contains(.troubleSleeping))
  }

  /// Setup gone through twice, with other answers the second time: "Start" still does what the page
  /// before it showed.
  @Test(arguments: Way.allCases, Way.allCases)
  func theSecondTimeStartDoesWhatThePageSaid(_ first: Way, _ second: Way) async throws {
    let phone = await AgainTests.phone()
    for (day, way) in [(7, first), (9, second)] {
      phone.go(day, 19)
      phone.lock.opened(at: phone.now)
      Self.open(phone)
      await phone.tap("begin")
      await Self.toStart(phone, way)
      let promised = Clock.nights(phone.drawn)
      await phone.tap("start")
      #expect(promised.count == 7, "\(way) \(phone.drawn.says)")
      for (evening, hours) in promised {
        let got = phone.lock.usual()?.byWeekday[evening]
        #expect(got?.isSame(as: hours) == true, "\(first) \(second) \(way) \(evening): \(hours)")
      }
      #expect(phone.lock.refused.isEmpty)
    }
  }

  /// Closed after any page and picked up again, it ends where it would have.
  @Test(arguments: Way.allCases)
  func closingHalfwayChangesNothingInTheEnd(_ way: Way) async throws {
    let whole = await AgainTests.phone()
    Self.open(whole)
    await whole.tap("begin")
    await Self.toStart(whole, way)
    await whole.tap("start")
    for cut in 1...6 {
      let phone = await AgainTests.phone()
      Self.open(phone)
      await phone.tap("begin")
      for _ in 0..<cut where phone.page != .firstPlan { await Self.goOn(phone, way) }
      await Self.comeBack(phone)
      await Self.toStart(phone, way)
      await phone.tap("start")
      #expect(phone.lock.usual() == whole.lock.usual(), "\(way) cut after \(cut)")
      #expect(phone.snapshot.situation == whole.snapshot.situation, "\(way) cut after \(cut)")
    }
  }

  /// Someone who had a lock before there was any setup, with nothing else known.
  static func older() async -> Phone {
    let phone = await Phone()
    _ = await phone.lock.send(
      .setUsual(
        UsualHours(
          weeknights: .init(lock: .init(22, 45), unlock: .init(6, 30)),
          weekend: .init(lock: .init(0, 15), unlock: .init(9)))), at: phone.now)
    _ = await phone.lock.send(.choose(AppChoice(data: Data([1]), count: 4)), at: phone.now)
    phone.go(7, 19)
    phone.lock.opened(at: phone.now)
    return phone
  }

  @Test(arguments: Way.allCases)
  func anOlderLockGetsWhatThePageSaid(_ way: Way) async throws {
    let phone = await Self.older()
    #expect(phone.hours != nil)
    Self.open(phone)
    let before = phone.lock.sent.count
    await phone.tap("begin")
    await Self.toStart(phone, way)
    #expect(phone.lock.sent.count == before)
    let promised = Clock.nights(phone.drawn)
    await phone.tap("start")
    #expect(promised.count == 7, "\(way) \(phone.drawn.says)")
    for (evening, hours) in promised {
      let got = phone.lock.usual()?.byWeekday[evening]
      #expect(
        got?.isSame(as: hours) == true, "\(way) \(evening): \(hours) \(String(describing: got))")
    }
    #expect(phone.lock.refused.isEmpty, "\(phone.lock.refused)")
  }

  /// The weekend goes to the lock as a second command, and iPhone can refuse that one alone.
  @Test func aRefusedWeekendIsNotPassedOverInSilence() async throws {
    let phone = await AgainTests.phone()
    Self.open(phone)
    await phone.tap("begin")
    await Self.toStart(phone, .weekends)
    let promised = Clock.nights(phone.drawn)
    var page = phone.page
    let steps = Setup.tap(.tap("start"), on: page, &phone.state, phone.snapshot)
    for step in steps {
      if case .go(let next) = step { page = next }
      guard case .send(let command) = step else { continue }
      if case .plan(.usualTimes(_, _, true)) = command { phone.lock.refuse(.timerRefused) }
      await phone.carryOut(command)
    }
    #expect(!phone.lock.refused.isEmpty)
    #expect(phone.hours?.isSame(as: promised[4]) == true)
    #expect(phone.lock.usual()?.byWeekday[6]?.isSame(as: promised[6]) == false)
    var now = phone.snapshot
    now.facts[FactKey<LockAnswer.Refusal>("lock.refused")] = Fact(
      .timerRefused, source: .told, asOf: phone.now)
    let says = Setup.page(.started, phone.state, now).says
    #expect(says.contains("iPhone didn’t take the lock times."), "\(says)")
  }
}
