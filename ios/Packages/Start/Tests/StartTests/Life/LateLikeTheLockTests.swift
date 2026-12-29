import Foundation
import Promises
import Testing

@testable import LockDevice
@testable import LockRules
@testable import Start

/// What waited in the app's note and what waited inside the lock end the same way: there's one rule for
/// what's late, and it's the lock's.
@MainActor @Suite(.serialized) struct LateLikeTheLockTests {
  /// iPhone's timers up to then, with the app closed.
  private func pass(_ iPhone: SimPhone, from: Date, to end: Date) {
    let monitor = SimLock(iPhone)
    var now = from
    func goOn(to later: Date) {
      iPhone.set {
        $0.ticks += later.timeIntervalSince(now)
        $0.clock = later
      }
      now = later
    }
    while let call = iPhone.nextCall(after: now), call.at <= end {
      goOn(to: call.at)
      monitor.wake(.timer(call.name, isStart: call.isStart), at: call.at)
    }
    goOn(to: end)
  }

  nonisolated static let day = DaytimeLock(
    id: UUID(), name: "Work", weekdays: Set(1...7), from: TimeOfDay(16, 0), to: TimeOfDay(17, 0))
  nonisolated static let waits: [TimeInterval] = [59, 61, 3 * 3600, 11 * 3600, 20 * 3600]

  /// Everything a note can hold, tapped in the morning, by day, before the lock and in the night.
  @Test(arguments: [(9, 0), (15, 50), (16, 30), (21, 0), (23, 40)])
  func aNoteGetsTheLocksOwnAnswer(_ hour: Int, _ minute: Int) async {
    let before = await Someone.ready("tonight", hour: 8)
    _ = await before.host.carryOut(.send(.lock(.saveDaytime(Self.day))))
    await before.host.settled()
    before.wait(till: hour, minute)
    let tapped = before.now
    let lock = before.start.lockPart.status(at: tapped).span?.lock ?? tapped
    let commands: [LockCommand] = [
      .lockLater(lock + 1800), .turnIn(lock - 1800, with: UUID()),
      .tonight(Span(lock: lock + 600, unlock: lock + 8 * 3600)), .skipTonight, .useUsualTonight,
      .skipDaytimeToday(Self.day.id), .unskipDaytime(Self.day.id), .pause(.away, until: nil),
      .resume, .setRules(NightRules(unlocksAWeek: 2)),
    ]
    for wait in Self.waits {
      let there = before.iPhone.asItIs()
      pass(there, from: tapped, to: tapped + wait)
      for command in commands {
        let way = "\(command) at \(hour):\(minute), \(Int(wait)) s late"
        let (held, noted) = (there.asItIs(), there.asItIs())
        let inTheLock = SimLock(held)
        // The app looks first when it's opened, and so does this one.
        await inTheLock.look(at: tapped + wait)
        let answer = await inTheLock.send(command, at: tapped)

        SimStart(noted, rest: PretendStart(Phone())).asked?.write(
          LockAsked([.init(command, at: tapped)]))
        let next = Someone(on: noted)
        next.now = tapped + wait
        await next.launch()
        await next.host.settled()
        let (one, other) = (inTheLock.book, next.start.lockPart.book)
        #expect(one.tonight == other.tonight && one.night == other.night, "\(way)")
        #expect(one.pause == other.pause && one.rules == other.rules, "\(way)")
        #expect(
          one.skippedToday == other.skippedToday && one.daytime == other.daytime, "\(way)")

        let said = next.host.snapshot().refusalSaid
        let isOver = LockRun(
          PhoneLock(held, held, in: held.calendar, .init()), in: held.calendar, asked: tapped
        ).isPast(
          command, .book(one, lost: []), at: tapped + wait)
        if case .refused(let why, _) = answer, !isOver {
          #expect(said == why, "\(way): the lock said \(why)")
        } else {
          #expect(said == nil, "\(way): \(answer)")
        }
      }
    }
  }

  /// "I'm up" at ten past six, and hours of the day begin two minutes later. The lock answers nobody for so long.
  /// Apps open all the same. At 6:12 iPhone calls the monitor, which finds that they're up: the night is over, and
  /// those hours lock their own apps and none of the night's. All of it is as if the lock had answered at once.
  @Test(arguments: [10.0, 150, 280, 600]) func imUpWithASilentLock(_ wait: TimeInterval)
    async throws
  {
    let someone = await Someone.ready("tonight")
    let work = DaytimeLock(
      id: UUID(), name: "Work", weekdays: Set(1...7), from: TimeOfDay(6, 12), to: TimeOfDay(9, 0))
    let itsOwn = AppChoice(data: Data([9]), count: 1)
    _ = await someone.host.carryOut(.send(.lock(.saveDaytime(work))))
    _ = await someone.host.carryOut(.send(.lock(.choose(itsOwn, for: work.id))))
    await someone.host.settled()
    someone.wait(till: 6, 10)
    let quick = Someone(on: someone.iPhone.asItIs())
    quick.now = someone.now
    await quick.launch()
    await someone.front()
    await someone.host.settled()
    try #require(someone.iPhone.isShut)
    let tapped = someone.now

    someone.iPhone.startCounting()
    someone.iPhone.stick(.lockWait)
    _ = await someone.host.carryOut(.send(.lock(.imUp)))
    #expect(!someone.iPhone.isShut && !someone.status.isLocked)
    pass(someone.iPhone, from: tapped, to: tapped + wait)
    someone.now = tapped + wait
    #expect(someone.iPhone.shutApps == (wait < 120 ? [] : [itsOwn]))
    _ = await quick.host.carryOut(.send(.lock(.imUp)))
    await quick.host.settled()
    pass(quick.iPhone, from: tapped, to: tapped + wait)
    quick.now = tapped + wait
    #expect(someone.iPhone.shutApps == quick.iPhone.shutApps)
    someone.iPhone.stick()
    await Someone.until { !someone.host.isLockSilent }
    await someone.host.settled()
    let book = someone.start.lockPart.book
    #expect(book.night == nil && book.ended?.at == tapped, "\(String(describing: book.ended))")

    for one in [someone, quick] {
      one.wait(until: tapped + 15 * 60)
      await one.front()
    }
    // The night is over and its apps are open. The hours of the day lock what they lock.
    #expect(someone.status.state == quick.status.state)
    #expect(someone.status.unlocksLeft == quick.status.unlocksLeft)
    #expect(someone.iPhone.shutApps == [itsOwn] && quick.iPhone.shutApps == [itsOwn])
    #expect(someone.start.lockPart.book.daytimeOn.map(\.id) == [work.id])
  }
}
