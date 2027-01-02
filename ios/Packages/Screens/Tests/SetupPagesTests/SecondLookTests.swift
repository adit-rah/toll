import Foundation
import Promises
import Testing

@testable import SetupPages

@Suite struct SecondLookTests {
  /// Their own lock times, chosen on "just the lock", as far as the plan.
  static func atThePlan(
    asleep: TimeOfDay, awake: TimeOfDay, at hour: Int
  ) async -> Phone {
    let phone = await Phone(day: 6, hour, 0)
    phone.says[.health] = false
    await phone.tap("begin")
    await phone.tap("type")
    phone.state.draft = .init(week: .init(asleep: asleep, awake: awake))
    await phone.tap("use")
    await phone.tap("answered")
    for _ in 0..<5 where phone.page != .firstPlan {
      switch phone.page {
      case .daySleep: await phone.tap("day-yes")
      case .offers: await phone.pastOffers()
      case .whichApps: await phone.chooseApps()
      default: break
      }
    }
    return phone
  }

  /// A lock that began this morning, and "Lock now" tapped after noon.
  @Test(arguments: [(TimeOfDay(11), TimeOfDay(18)), (TimeOfDay(12), TimeOfDay(19))])
  func lockNowAfterNoonLocksUntilTheTimeItSays(asleep: TimeOfDay, awake: TimeOfDay) async {
    let phone = await Self.atThePlan(asleep: asleep, awake: awake, at: 13)
    await phone.tap("start")
    #expect(phone.page == .pastLock)
    let says = phone.drawn.says
    #expect(says.contains { $0.hasPrefix("Lock now until") }, "\(says)")
    await phone.tap("lock-now")
    let status = phone.lock.status(at: phone.now)
    #expect(status.isLocked, "\(says), refused \(phone.lock.refused)")
    #expect(status.span.map { phone.snapshot.clock($0.unlock) } == awake)
  }

  /// Lock times of their own, chosen and then given up again before Start.
  @Test(arguments: [true, false])
  func ownLockTimesTakenBackLeaveNothingBehind(typed: Bool) async {
    let phone = await Phone()
    phone.says[.health] = !typed
    await phone.tap("begin")
    if typed {
      await phone.tap("type")
      phone.state.draft = .init(week: .init(asleep: .init(23, 40), awake: .init(7)))
      await phone.tap("use")
    } else {
      phone.sleeps(.init(23, 40), .init(7))
      await phone.tap("health")
    }
    await phone.choose("keeps", "scheduleChanges")
    await phone.tap("answered")
    await phone.tap("evening-4")
    await phone.put(.step("lock", -24))
    await phone.tap("back")
    phone.page = .lockDays
    await phone.tap("use")
    await phone.chooseApps()
    #expect(phone.page == .firstPlan)
    #expect(phone.hours?.lock == TimeOfDay(21, 10))

    phone.page = .keepsUp
    await phone.choose("keeps", "scheduleChanges")
    await phone.tap("answered")
    if phone.page == .foundTimes { await phone.tap("use-found") }
    if phone.page == .whichApps { await phone.chooseApps() }
    phone.page = .firstPlan
    let says = phone.drawn.says
    await phone.tap("start")
    #expect(phone.hours?.lock == TimeOfDay(23, 10), "\(says)")
  }

  /// Two evenings whose locks overlap, both begun: "Lock now" holds as long as it says.
  @Test func overlappingEvenings() async {
    let phone = await Phone(day: 6, 16, 30)
    phone.says[.health] = false
    phone.page = .keepsUp
    await phone.choose("keeps", "scheduleChanges")
    await phone.tap("answered")
    var days: [Int: UsualHours.Hours] = [:]
    for day in 1...7 { days[day] = .init(lock: .init(23), unlock: .init(7)) }
    days[3] = .init(lock: .init(10), unlock: .init(20))
    days[4] = .init(lock: .init(16), unlock: .init(23))
    phone.state.dayDraft = UsualHours(byWeekday: days)
    await phone.tap("use")
    if phone.page == .whichApps { await phone.chooseApps() }
    if phone.page == .daySleep {
      await phone.tap("day-yes")
      await phone.pastOffers()
    }
    await phone.tap("start")
    #expect(phone.page == .pastLock)
    let says = phone.drawn.says
    #expect(says.contains("Lock now until 8:00 pm"), "\(says)")
    await phone.tap("lock-now")
    let status = phone.lock.status(at: phone.now)
    #expect(status.isLocked, "\(says), refused \(phone.lock.refused)")
    #expect(status.span.map { phone.snapshot.clock($0.unlock) } == TimeOfDay(20), "\(says)")
  }
}
