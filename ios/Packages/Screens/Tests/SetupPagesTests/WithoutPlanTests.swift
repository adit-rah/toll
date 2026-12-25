import Foundation
import Promises
import Testing

@testable import SetupPages

/// The plan on this phone is there and can't be read. The lock must still be one tap away.
@Suite struct WithoutPlanTests {
  /// Left at "Start" with the lock paused, and the app opens again without its plan.
  private static func halfway(_ hour: Int) async -> Phone {
    let phone = await ThirdLookTests.atThePlan(hour)
    phone.restart(planIsShut: true)
    phone.reopen()
    return phone
  }

  @Test(arguments: [19, 23])
  func theLockAndNothingElseGoesOnToStart(_ hour: Int) async throws {
    let phone = await Self.halfway(hour)
    if hour == 23 { phone.go(6, 23, 30) }
    #expect(phone.drawn.says.contains("Your plan can’t be read right now."))
    #expect(phone.drawn.main?.id == "try-again")
    #expect(phone.drawn.label("lock-only") == "Lock my apps, nothing else")
    await phone.tap("lock-only")
    #expect(phone.page == .justTheLock)
    #expect(phone.drawn.others.isEmpty)
    await phone.tap("just-lock")
    for _ in 0..<4 where phone.page != .firstPlan {
      if let main = phone.drawn.main { await phone.tap(main.id) }
    }
    #expect(phone.drawn.title?.text == "Just the lock")
    #expect(phone.drawn.says.contains("11:10 pm to 7:00 am"), "\(phone.drawn.says)")
    #expect(phone.lock.shut(until: phone.now + 2 * 86_400).isEmpty)
    await phone.tap("start")
    if hour == 23 {
      #expect(phone.page == .pastLock)
      await phone.tap("tomorrow")
    }
    #expect(phone.lock.refused.isEmpty)
    let first = try #require(phone.lock.shut(until: phone.now + 2 * 86_400).first)
    #expect(first.lock == Phone.date(hour == 23 ? 7 : 6, 23, 10, phone.calendar))
    #expect(first.unlock == Phone.date(hour == 23 ? 8 : 7, 7, 0, phone.calendar))
  }

  /// Someone who has given no time yet sets the lock's own.
  @Test func withNoTimesTheySetThem() async {
    let phone = await Phone()
    await phone.tap("begin")
    phone.restart(planIsShut: true)
    phone.reopen()
    await phone.tap("lock-only")
    await phone.tap("just-lock")
    #expect(phone.page == .lockTimes)
    await phone.put(.step("lock", -6))
    await phone.tap("use")
    await phone.tap("choose")
    #expect(phone.drawn.says.contains("10:30 pm to 7:00 am"), "\(phone.drawn.says)")
    await phone.tap("start")
    #expect(phone.lock.isShut(at: Phone.date(6, 22, 31, phone.calendar)))
  }

  /// The plan hears it once it's back, and then leaves their sleep and their times alone.
  @Test func thePlanHearsItOnceItIsBack() async {
    let phone = await Self.halfway(19)
    await phone.tap("lock-only")
    await phone.tap("just-lock")
    if phone.page == .whichApps { await phone.tap("choose") }
    await phone.tap("start")
    #expect(Setup.owed(phone.snapshot).isEmpty)
    phone.restart(planIsShut: false)
    #expect(!phone.snapshot.situation.contains(.justTheLock))
    await phone.carryOut(Setup.owed(phone.snapshot))
    #expect(phone.snapshot.situation.contains(.justTheLock))
    #expect(Setup.owed(phone.snapshot).isEmpty)
    #expect(phone.hours?.lock == TimeOfDay(23, 10) && phone.lock.refused.isEmpty)
    #expect(await phone.live(30).allSatisfy { !$0.locksEarlier })
  }

  /// Whoever finished has their lock, so there's nothing to choose. Nobody is sent to a page about
  /// their sleep.
  @Test func onlyWhoeverIsSettingUpIsAsked() async {
    let phone = await ThirdLookTests.atThePlan()
    await phone.tap("start")
    phone.restart(planIsShut: true)
    phone.reopen()
    #expect(phone.page == .tonight)
    for page in Setup.pages where page != .justTheLock {
      phone.page = page
      #expect(phone.drawn.label("lock-only") == nil, "\(page)")
    }
    let other = await Self.halfway(19)
    await other.tap("lock-only")
    await other.tap("just-lock")
    for page in [PageID.sleepTimes, .keepsUp, .typeTimes, .foundTimes, .intoBed, .howOften] {
      other.page = page
      #expect(other.drawn.main?.id == "try-again", "\(page)")
    }
  }
}
