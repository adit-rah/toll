import Foundation
import Promises
import Testing

@testable import PlanEngine

/// A year with someone who falls asleep some minutes after whatever their lock is, night by night.
private struct Sleeper {
  var world = World()
  var nights: [SleepDay] = []
  var offers: [(day: Int, change: PlanChange)] = []
  var yes = true
  var unlocks = 0
  /// Minutes from lock to sleep, taken in turn.
  var gaps: [Int]

  mutating func year(days: Int = 364) async {
    nights = await world.setUp(asleep: .init(0), wake: .init(8))
    for day in 0..<days {
      if world.night(day).weekday(in: world.calendar) == 1 { await sunday(day) }
      live(day)
    }
  }

  private mutating func sunday(_ day: Int) async {
    let now = world.at(day, 12)
    world.planner.read(nights: nights, at: now)
    guard let offer = world.planner.offer(at: now) else { return }
    offers.append((day, offer.change))
    _ = await world.planner.send(.answer(offer.id, yes: yes), at: now)
  }

  private mutating func live(_ day: Int) {
    let night = world.night(day)
    guard let hours = world.lock.usual()?.byWeekday[night.weekday(in: world.calendar)],
      let span = night.span(lock: hours.lock, unlock: hours.unlock, in: world.calendar)
    else { return }
    world.record(day, unlocks: unlocks)
    let asleep = span.lock.addingTimeInterval(Double(gaps[day % gaps.count] * 60))
    nights.append(
      SleepDay(
        asleep: asleep, wake: span.unlock.addingTimeInterval(-30 * 60),
        zone: world.calendar.timeZone.identifier))
  }

  var said: [String] { offers.map { "\($0.change)" } }
}

private func time(_ hour: Int, _ minute: Int) -> String {
  "TimeOfDay(minutes: \(hour * 60 + minute))"
}

@Suite struct GapTests {
  @Test func someoneAsleepSoonIsOfferedALaterLockOnce() async {
    var sleeper = Sleeper(gaps: [10])
    await sleeper.year()
    #expect(sleeper.offers.map(\.change) == [.lockLater(.init(23, 50))])
    #expect(sleeper.world.lockTime == .init(23, 50))
  }

  @Test func someoneWhoTakesLongerIsOfferedAnEarlierLockOnce() async {
    var sleeper = Sleeper(gaps: [45])
    await sleeper.year()
    #expect(sleeper.said.count == 1)
    #expect(sleeper.said.first?.hasPrefix("lockSooner") == true)
    #expect(sleeper.world.lockTime == .init(23, 15))
    // Not before there are 4 weeks of nights to take the middle of.
    #expect((sleeper.offers.first?.day ?? 0) >= 28)
  }

  /// Falling asleep this much later is the older "you fall asleep later" question's, and the gap
  /// never answers it the other way round.
  @Test func someoneAsleepVeryLateIsNeverOfferedAnEarlierLockByTheGap() async {
    for yes in [true, false] {
      var sleeper = Sleeper(yes: yes, gaps: [90])
      await sleeper.year()
      #expect(sleeper.said.first?.hasPrefix("lockLater") == true)
      #expect(!sleeper.said.contains { $0.hasPrefix("lockSooner") })
    }
  }

  /// The middle is 20 minutes past the assumed gap, but the nights are all over the place. The same
  /// fortnight comes round, so no other question finds a trend in it.
  @Test func someoneWhoVariesALotIsOfferedNoNewGap() async {
    var sleeper = Sleeper(gaps: [
      -20, 120, -10, 115, 50, -15, 125, 120, -20, 115, -10, 50, 125, -15,
    ])
    await sleeper.year()
    #expect(!sleeper.said.contains { $0.hasPrefix("lockSooner") || $0.hasPrefix("lockLater") })
  }

  @Test func aNoIsKept() async {
    for gap in [10, 45] {
      var sleeper = Sleeper(yes: false, gaps: [gap])
      await sleeper.year()
      #expect(sleeper.said.count == 1)
      #expect(sleeper.world.lockTime == .init(23, 30))
    }
  }

  @Test func nightsWithAnUnlockAfterTheLockDontCount() async {
    var sleeper = Sleeper(unlocks: 1, gaps: [45])
    await sleeper.year()
    #expect(sleeper.said == [])
  }

  @Test func theUsualGapIsAskedNothing() async {
    var sleeper = Sleeper(gaps: [10, 40, 30, 20, 50, 35, 25])
    await sleeper.year()
    #expect(sleeper.said == [])
  }

  @Test func someoneWithJustTheLockIsAskedNothing() async {
    var sleeper = Sleeper(gaps: [45])
    _ = await sleeper.world.planner.send(
      .set(.justTheLock, true), at: sleeper.world.at(0, 12))
    await sleeper.year()
    #expect(sleeper.said == [])
  }

  /// Asleep an hour and a half after the lock: an earlier one would only be a longer wait. They're
  /// asked about a later one, and a no doesn't turn that round.
  @Test(arguments: [true, false])
  func someoneAsleepLongAfterIsNeverOfferedAnEarlierLockInstead(_ yes: Bool) async {
    var sleeper = Sleeper(gaps: [90])
    sleeper.yes = yes
    await sleeper.year()
    #expect(!sleeper.offers.isEmpty)
    if !yes {
      for one in sleeper.offers {
        if case .earlier = one.change { Issue.record("day \(one.day): \(sleeper.said)") }
      }
    }
  }
}
