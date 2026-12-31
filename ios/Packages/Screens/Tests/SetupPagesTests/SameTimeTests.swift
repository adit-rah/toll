import Foundation
import Promises
import StandIns
import Testing
import Words

@testable import SetupPages

/// A page may name a lock time before "Start" only if it's the one the lock then takes. So each of
/// these reads the pages, presses the button, and looks at what the lock does.
@Suite struct SameTimeTests {
  struct Sleeper: Sendable, CustomTestStringConvertible {
    let week: SleepTimes
    let weekend: SleepTimes?
    var testDescription: String {
      func said(_ times: SleepTimes) -> String {
        "\(Format.time(times.asleep))-\(Format.time(times.awake))"
      }
      return said(week) + (weekend.map { ", " + said($0) } ?? "")
    }
    init(_ asleep: TimeOfDay, _ awake: TimeOfDay, _ weekend: SleepTimes? = nil) {
      week = SleepTimes(asleep: asleep, awake: awake)
      self.weekend = weekend
    }
  }
  static let sleepers = [
    Sleeper(.init(23, 40), .init(7)),
    Sleeper(.init(23, 30), .init(7), SleepTimes(asleep: .init(0, 30), awake: .init(9))),
    Sleeper(.init(23, 30), .init(7), SleepTimes(asleep: .init(2), awake: .init(10))),
    Sleeper(.init(0, 30), .init(8)), Sleeper(.init(3), .init(11)), Sleeper(.init(21), .init(5)),
    Sleeper(.init(6, 30), .init(14)), Sleeper(.init(9), .init(16)),
    Sleeper(.init(11), .init(18), SleepTimes(asleep: .init(12, 15), awake: .init(19))),
    Sleeper(.init(12, 30), .init(20)), Sleeper(.init(15), .init(22)),
  ]

  private static func atThePlan(_ sleeper: Sleeper, _ day: Int, _ hour: Int) async -> Phone {
    let phone = await BreakerTests.typed(sleeper.week.asleep, sleeper.week.awake, at: hour)
    phone.go(day, hour, 20)
    if let weekend = sleeper.weekend {
      phone.state.draft = .init(week: sleeper.week, weekend: weekend)
      phone.page = .weekendTimes
      await phone.tap("use-both")
    }
    await BreakerTests.toPlan(phone)
    return phone
  }

  /// From a Thursday to a Sunday, so both edges of the weekend are in it.
  @Test(arguments: sleepers, [7, 8, 9, 10])
  func theLockTakesTheTimeThePagesNamed(_ sleeper: Sleeper, _ day: Int) async throws {
    for hour in [0, 3, 6, 9, 11, 12, 13, 17, 20, 23] {
      let phone = await Self.atThePlan(sleeper, day, hour)
      let at: Comment = "\(day), \(hour):20"
      #expect(phone.page == .firstPlan, at)
      let named = try #require(LockTimes(phone.snapshot))
      for time in [named.week, named.weekend].compactMap({ $0 }) {
        #expect(phone.drawn.says.contains(Setup.words.range(time).plain), at)
      }
      let promised = try #require(named.next(phone.snapshot))
      let isPast = named.on(phone.snapshot)
      await phone.tap("start")
      #expect((phone.page == .pastLock) == (isPast != nil), at)
      if phone.page == .pastLock {
        #expect(phone.drawn.says.contains(Self.label(promised.lock, phone)), at)
        await phone.tap("tomorrow")
      }
      let lock = phone.snapshot.lock
      #expect(lock.outlook == .locks(promised), at)
      #expect(!phone.lock.status(at: promised.lock.addingTimeInterval(-60)).isLocked, at)
      #expect(phone.lock.status(at: promised.lock.addingTimeInterval(60)).isLocked, at)
      #expect(phone.lock.refused.isEmpty, at)
    }
  }

  /// "Start tomorrow at …" as someone would work it out from a calendar.
  private static func label(_ lock: Date, _ phone: Phone) -> String {
    let time = phone.snapshot.text(phone.snapshot.clock(lock))
    let isToday = phone.calendar.isDate(
      lock.addingTimeInterval(-1), inSameDayAs: phone.now)
    return "Start \(isToday ? "at" : "tomorrow at") \(time)".plain
  }

  @Test(arguments: sleepers)
  func lockNowLastsAsLongAsItSays(_ sleeper: Sleeper) async throws {
    for hour in 0..<24 {
      let phone = await Self.atThePlan(sleeper, 7, hour)
      await phone.tap("start")
      guard phone.page == .pastLock, phone.drawn.main?.id == "lock-now" else { continue }
      let said = try #require(phone.drawn.main?.label.text)
      await phone.tap("lock-now")
      let unlock = try #require(phone.snapshot.lock.span?.unlock)
      #expect(phone.snapshot.lock.isLocked, "\(hour)")
      #expect(said == Setup.words.lockNow(until: phone.snapshot.clock(unlock)).text, "\(hour)")
    }
  }

  // MARK: - When nothing will lock

  /// What keeps apps from locking is said as it is, and no page gives a lock time then.
  @Test(arguments: [
    (LockState.notSetUp(.access), "Turn on Screen Time access to use app locking."),
    (.broken(.accessOff), "Turn on Screen Time access to use app locking."),
    (.notSetUp(.apps), "You haven’t chosen any apps."),
    (.broken(.appsGone), "Choose your apps again."),
    (.broken(.timersRefused), "iPhone didn’t take the lock times."),
    (.broken(.filesUnusable), "Your lock settings can’t be read."),
  ])
  func whyNothingWillLock(_ state: LockState, _ why: String) async {
    let phone = await Self.atThePlan(Self.sleepers[1], 7, 20)
    var now = phone.snapshot
    now.lock = LockStatus(state, span: now.lock.span, apps: 6, unlocksLeft: 3, version: 1)
    phone.state.kept.keepsUp = [.cantStopThinking]
    phone.state.kept.bed = .init(22, 30)
    let plan = Setup.page(.firstPlan, phone.state, now).says
    #expect(plan.contains("Nothing locks yet") && plan.contains { $0.hasPrefix(why) }, "\(plan)")
    #expect(plan.contains("Start without locking"))
    for id in [PageID.typeTimes, .weekendTimes, .foundTimes, .intoBed, .pastLock, .widgetSteps] {
      let says = Setup.page(id, phone.state, now).says
      #expect(
        !says.contains {
          $0.contains("lock at") || $0.contains("will lock") || $0.contains("before you sleep")
        }, "\(says)")
      #expect(!says.contains { $0.hasPrefix("Lock now") || $0 == "Start tonight" }, "\(says)")
    }
  }

  /// Right after "No" to Screen Time, a step back to the times promises nothing either.
  @Test func aRefusalIsRememberedOnTheWayBack() async {
    let phone = await BreakerTests.typed(.init(23, 40), .init(7), at: 19)
    phone.page = .typeTimes
    #expect(phone.drawn.says.contains("Apps lock 30 min before you sleep, at 11:10 pm."))
    phone.says[.screenTime] = false
    phone.page = .whichApps
    await phone.chooseApps()
    phone.page = .typeTimes
    #expect(
      !phone.drawn.says.contains { $0.contains("will lock") || $0.contains("before you sleep") })
  }
}

extension Phrase {
  fileprivate var plain: String { text.plain }
}
extension String {
  fileprivate var plain: String { replacingOccurrences(of: "\u{a0}", with: " ") }
}
