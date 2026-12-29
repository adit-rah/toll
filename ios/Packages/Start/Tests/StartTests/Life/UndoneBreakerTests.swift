import Foundation
import Promises
import Testing

@testable import Start

/// Something the lock said yes to and then didn't do. While that's so, they're told. Once it isn't, they
/// aren't.
@MainActor @Suite(.serialized) struct UndoneBreakerTests {
  private static let rules = LockCommand.setRules(NightRules(unlocksAWeek: 5))
  private static let work = DaytimeLock(
    id: UUID(), name: "Work", weekdays: Set(1...7), from: TimeOfDay(13, 0), to: TimeOfDay(15, 0))

  /// Taps these with the lock stuck, and then the disk is full.
  private func refuse(_ someone: Someone, _ commands: LockCommand..., isAway: Bool = false) async {
    let host: AppHost = someone.host
    someone.iPhone.stick(.lockWait)
    for command in commands { _ = await host.carryOut(.send(.lock(command))) }
    let leaving = isAway ? Task { await host.leave() } : nil
    try? await Task.sleep(for: .milliseconds(50))
    someone.iPhone.set { $0.isFull = true }
    someone.iPhone.stick()
    await host.settled()
    await leaving?.value
    try? await Task.sleep(for: .milliseconds(100))
    someone.iPhone.set { $0.isFull = false }
  }
  private func said(_ someone: Someone) -> LockAnswer.Refusal? {
    someone.host.snapshot().refusalSaid
  }

  /// Tonight won't be skipped after all, whatever time of the day it was tapped.
  @Test(arguments: [0, 9, 11, 13, 20]) func aSkipThatDidntHappenIsSaid(_ hour: Int) async throws {
    let someone = await Someone.ready("tonight", hour: 13)
    if hour == 0 {
      // Before the lock of a night that's to begin at 1:00.
      let late = UsualHours(every: .init(lock: TimeOfDay(1, 0), unlock: TimeOfDay(8, 0)))
      _ = await someone.host.carryOut(.send(.lock(.setUsual(late))))
      await someone.host.settled()
    }
    someone.wait(till: hour, 20)
    await someone.front()
    await someone.host.settled()
    let planned = someone.status.span
    await refuse(someone, .skipTonight)
    // The lock looks again, now that there's room.
    await someone.front()
    await someone.host.settled()
    try #require(someone.status.span == planned, "\(someone.status)")
    #expect(said(someone) != nil, "\(someone.status.state)")
  }

  /// The day of a daytime lock, told the same way.
  @Test func aSkippedDaytimeLockThatIsntIsSaid() async throws {
    let someone = await Someone.ready("tonight", hour: 13)
    _ = await someone.host.carryOut(.send(.lock(.saveDaytime(Self.work))))
    await someone.host.settled()
    someone.wait(till: 9)
    await someone.front()
    await refuse(someone, .skipDaytimeToday(Self.work.id))
    #expect(said(someone) != nil)
    someone.wait(till: 14)
    try #require(someone.iPhone.isShut)
  }

  /// Two things weren't done, and the later of them is put right. The other still isn't.
  @Test func theOtherOneIsStillSaid() async throws {
    let someone = await Someone.ready("tonight")
    await refuse(someone, Self.rules, .skipTonight)
    _ = await someone.host.carryOut(.send(.lock(.skipTonight)))
    await someone.host.settled()
    try #require(someone.host.snapshot().rules.unlocksAWeek != 5)
    #expect(said(someone) != nil)
  }

  /// It ended badly with the app away, and iPhone closed the app before anyone saw a page.
  @Test func aNoThatNobodySawOutlastsTheApp() async throws {
    let someone = await Someone.ready("tonight")
    await refuse(someone, Self.rules, isAway: true)
    let next = await someone.reopened()
    #expect(next.host.snapshot().rules.unlocksAWeek == 5 || said(next) != nil)
  }

  /// The disk had no room for a moment. The words don't send anyone to the App Store for that.
  @Test func aFullDiskIsNotANewerVersion() async {
    let someone = await Someone.ready("tonight")
    await refuse(someone, Self.rules)
    #expect(said(someone) == .notDone)
  }

  /// They wanted something else since, by another way than the same command.
  @Test func whatTheyNoLongerWantIsNotSaid() async {
    let someone = await Someone.ready("tonight")
    await refuse(someone, .saveDaytime(Self.work))
    _ = await someone.host.carryOut(.send(.lock(.deleteDaytime(Self.work.id))))
    await someone.host.settled()
    #expect(said(someone) == nil)
    await refuse(someone, .pause(.away, until: nil))
    _ = await someone.host.carryOut(.send(.lock(.resume)))
    await someone.host.settled()
    #expect(said(someone) == nil)
  }

  /// Done from the Home Screen meanwhile. It's as they asked.
  @Test func whatWasDoneAnotherWayIsNotSaid() async {
    let someone = await Someone.ready("tonight")
    await refuse(someone, Self.rules, isAway: true)
    _ = await SimLock(someone.iPhone).send(Self.rules, at: someone.now)
    await someone.front()
    #expect(said(someone) == nil)
  }
}
