import Foundation
import Pages
import Promises
import Testing

@testable import SetupPages

/// Something changes between the plan page and "Start". Run over the real lock.
@Suite struct ThirdLookTests {
  static func atThePlan(_ hour: Int = 19) async -> Phone {
    let phone = await BreakerTests.typed(.init(23, 40), .init(7), at: hour)
    await BreakerTests.toPlan(phone)
    return phone
  }

  /// Presses whatever the plan page and the one after it lead with, never "Lock now".
  static func start(_ phone: Phone) async {
    await phone.tap("start")
    if phone.page == .pastLock {
      let button = phone.drawn.main?.id == "start" ? "start" : "tomorrow"
      await phone.tap(button)
    }
  }

  static func promises(_ page: Page) -> Bool {
    page.main?.label.text == "Start tonight"
  }

  /// Shut just after the next lock time the page had named.
  static func locksOnTime(_ phone: Phone, day: Int) -> Bool {
    phone.lock.isShut(at: Phone.date(day, 23, 11, phone.calendar))
  }

  enum Change: CaseIterable { case accessOff, accessBack, unpicked, unpickedAndPicked }

  static func apply(_ change: Change, _ phone: Phone) async {
    switch change {
    case .accessOff, .accessBack:
      phone.lock.iPhone.access = .off
      phone.allowed[.screenTime] = false
      phone.lock.opened(at: phone.now)
      if change == .accessBack {
        phone.lock.iPhone.access = .allowed
        phone.allowed[.screenTime] = true
        phone.lock.opened(at: phone.now)
      }
    case .unpicked, .unpickedAndPicked:
      _ = await phone.lock.send(.choose(AppChoice()), at: phone.now)
      if change == .unpickedAndPicked {
        _ = await phone.lock.send(
          .choose(AppChoice(data: Data([2]), count: 3)), at: phone.now)
      }
    }
  }

  @Test func unchangedItLocks() async {
    let phone = await Self.atThePlan()
    #expect(Self.promises(phone.drawn), "\(phone.drawn.says)")
    await Self.start(phone)
    #expect(Self.locksOnTime(phone, day: 6), "\(phone.snapshot.lock), \(phone.lock.refused)")
  }

  /// The page is looked at again, and then whatever it leads with is pressed.
  @Test(arguments: Change.allCases, [19, 23])
  func thePageTellsTheTruth(_ change: Change, hour: Int) async {
    let phone = await Self.atThePlan(hour == 23 ? 19 : hour)
    phone.go(6, hour, 30)
    await Self.apply(change, phone)
    var says = phone.drawn.says
    let promised = Self.promises(phone.drawn)
    await Self.start(phone)
    says += [phone.page.rawValue]
    let day = hour == 23 ? 7 : 6
    #expect(
      Self.locksOnTime(phone, day: day) == promised,
      "\(says), \(phone.snapshot.lock), refused \(phone.lock.refused)")
  }

  // MARK: - A plan that can't be read

  static func unreadable(_ phone: Phone) -> Snapshot {
    var now = phone.snapshot
    now.planState = .unreadable
    now.situation = []
    now.facts = Facts()
    return now
  }

  @Test(arguments: Setup.pages)
  func everyPageSaysSoAndPromisesNothing(_ page: PageID) async {
    let phone = await Self.atThePlan()
    let now = Self.unreadable(phone)
    let drawn = Setup.page(page, Setup.start(page, now), now)
    let says = drawn.says
    #expect(
      !says.contains {
        $0.contains("will lock") || $0.contains("before you sleep") || $0 == "Start tonight"
      }, "\(says)")
    if ![PageID.firstWindow, .widgetOffer, .widgetSteps, .justTheLock].contains(page) {
      #expect(drawn.main?.id == "try-again", "\(says)")
    }
  }

  /// "Lock my apps, nothing else" needs nothing from the plan.
  @Test func justTheLockStillWorks() async {
    let phone = await Self.atThePlan()
    let now = Self.unreadable(phone)
    var state = Setup.start(.justTheLock, now)
    let page = Setup.page(.justTheLock, state, now)
    #expect(page.says.contains("Use just the lock"), "\(page.says)")
    #expect(!Setup.tap(.tap("just-lock"), on: .justTheLock, &state, now).isEmpty)
  }

  // MARK: - A flight halfway through

  @Test(
    arguments: [
      ("America/Toronto", "Asia/Tokyo"), ("Asia/Tokyo", "America/Toronto"),
      ("America/Toronto", "America/Los_Angeles"), ("America/Los_Angeles", "America/Toronto"),
    ], [11, 19, 22, 23])
  func theLockTakesTheNamedTimeWhereTheyLand(_ flight: (String, String), hour: Int) async {
    let phone = await Phone(flight.0, day: 6, hour, 50)
    phone.says[.health] = false
    await phone.tap("begin")
    await phone.tap("type")
    phone.state.draft = .init(week: .init(asleep: .init(23, 40), awake: .init(7)))
    await phone.tap("use")
    await phone.tap("answered")
    await BreakerTests.toPlan(phone)
    await phone.fly(to: flight.1)
    let says = phone.drawn.says
    #expect(says.contains("11:10 pm to 7:00 am"), "\(says)")
    let named = LockTimes(phone.snapshot)
    let next = named?.next(phone.snapshot)
    let on = named?.on(phone.snapshot)
    await Self.start(phone)
    guard let next else {
      Issue.record("no time was named")
      return
    }
    let why = "\(phone.snapshot.lock), refused \(phone.lock.refused), on \(String(describing: on))"
    #expect(!phone.lock.isShut(at: phone.now), "\(why)")
    #expect(!phone.lock.isShut(at: next.lock.addingTimeInterval(-120)), "\(why)")
    #expect(phone.lock.isShut(at: next.lock.addingTimeInterval(120)), "\(why)")
  }
}
