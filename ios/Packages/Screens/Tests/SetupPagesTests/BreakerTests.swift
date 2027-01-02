import Foundation
import Promises
import Testing

@testable import SetupPages

@Suite struct BreakerTests {
  /// Up to the plan, with times typed. `ticks` are the rows of "What keeps you up?".
  static func typed(
    _ asleep: TimeOfDay, _ awake: TimeOfDay, at hour: Int, ticks: [KeptUpBy] = []
  ) async -> Phone {
    let phone = await Phone(day: 6, hour, 0)
    phone.says[.health] = false
    phone.page = .typeTimes
    phone.state.draft = .init(week: .init(asleep: asleep, awake: awake))
    await phone.tap("use")
    for tick in ticks { await phone.choose("keeps", tick.rawValue) }
    await phone.tap("answered")
    return phone
  }

  static func toPlan(_ phone: Phone) async {
    for _ in 0..<6 where phone.page != .firstPlan {
      switch phone.page {
      case .daySleep: await phone.tap("day-yes")
      case .intoBed: await phone.tap("bed-set")
      case .whichApps: await phone.chooseApps()
      case .foundTimes: await phone.tap("use-found")
      case .askTimes: await phone.tap("type")
      case .offers: await phone.tap("offered")
      case .typeTimes, .lockTimes: await phone.tap("use")
      default: return
      }
    }
  }

  /// "Start tomorrow" after noon, inside a lock that began this morning.
  @Test(arguments: [(TimeOfDay(11), TimeOfDay(18), 13), (TimeOfDay(6, 30), TimeOfDay(14), 12)])
  func startTomorrowDoesNotLockNow(asleep: TimeOfDay, awake: TimeOfDay, hour: Int) async {
    let phone = await Self.typed(asleep, awake, at: hour)
    await Self.toPlan(phone)
    await phone.tap("start")
    #expect(phone.page == .pastLock)
    #expect(phone.drawn.says.contains { $0.hasPrefix("Start ") }, "\(phone.drawn.says)")
    await phone.tap("tomorrow")
    #expect(!phone.lock.status(at: phone.now).isLocked)
  }

  /// Unticked again, nothing about getting into bed should still move the lock.
  @Test func untickedThinkingLeavesTheLockWhereThePageSays() async {
    let phone = await Self.typed(.init(23), .init(7), at: 19, ticks: [.cantStopThinking])
    await phone.put(.step("bed", -12))
    await Self.toPlan(phone)
    phone.page = .keepsUp
    await phone.choose("keeps", "cantStopThinking")
    await phone.tap("answered")
    await Self.toPlan(phone)
    phone.page = .typeTimes
    #expect(phone.drawn.says.contains("Apps lock 30 min before you sleep, at 10:30 pm."))
    await phone.tap("use")
    await Self.toPlan(phone)
    #expect(phone.hours?.lock == TimeOfDay(22, 30))
  }

  /// A night the lock can't hold, read from Health: the steppers still have to move.
  @Test(arguments: [(TimeOfDay(21), TimeOfDay(10))])
  func foundTimesCanBeChanged(asleep: TimeOfDay, awake: TimeOfDay) async {
    let phone = await Phone()
    phone.sleeps(asleep, awake)
    await phone.tap("begin")
    await phone.tap("health")
    await phone.tap("answered")
    if phone.page == .foundTimes { await phone.tap("change") }
    let before = phone.drawn.says
    for id in ["asleep", "awake"] {
      for by in [-1, 1] { await phone.put(.step(id, by)) }
    }
    #expect(phone.drawn.says != before, "\(phone.page.rawValue): \(before)")
  }

  /// The times typed by someone who sleeps in the day are the ones the lock gets.
  @Test func aDaySleepersTypedTimesReachTheLock() async {
    let phone = await Self.typed(.init(9), .init(16), at: 19)
    await Self.toPlan(phone)
    await phone.tap("start")
    #expect(phone.hours?.lock == TimeOfDay(8, 30) && phone.hours?.unlock == TimeOfDay(16))
    #expect(await phone.live(30).allSatisfy { !$0.locksEarlier })
  }
}
