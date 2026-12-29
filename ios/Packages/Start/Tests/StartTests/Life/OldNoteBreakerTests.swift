import Foundation
import Promises
import Testing

@testable import Start

/// The same tap twice: done at once on one iPhone, and only written down on the other, whose app is
/// opened again later. By the next day they agree.
@MainActor @Suite(.serialized) struct OldNoteBreakerTests {
  struct Life: Sendable, CustomTestStringConvertible {
    var name: String
    var date: DateComponents? = nil
    /// Skipped earlier that day, before the tap.
    var before: LockCommand? = nil
    /// Nil for half an hour later than it was to lock.
    var command: LockCommand?
    /// Tapped at, and opened again so much later.
    var at: (Int, Int)
    var later: TimeInterval
    var zone: String? = nil
    var testDescription: String { name }
  }
  nonisolated static let lives: [Life] = [
    Life(name: "around noon", command: .skipTonight, at: (11, 55), later: 600),
    Life(name: "morning to evening", command: .skipTonight, at: (9, 0), later: 9 * 3600),
    Life(name: "evening to next noon", command: .skipTonight, at: (20, 0), later: 16 * 3600 + 60),
    Life(name: "three days", command: .skipTonight, at: (20, 0), later: 72 * 3600),
    Life(
      name: "three days, later", at: (20, 0), later: 72 * 3600),
    Life(
      name: "usual again", before: .skipTonight, command: .useUsualTonight, at: (20, 0), later: 600),
    Life(
      name: "usual again, next day", before: .skipTonight,
      command: .useUsualTonight, at: (20, 0),
      later: 24 * 3600),
    Life(
      name: "spring", date: DateComponents(year: 2026, month: 3, day: 7), command: .skipTonight,
      at: (20, 0), later: 15 * 3600),
    Life(
      name: "autumn", date: DateComponents(year: 2026, month: 10, day: 31), command: .skipTonight,
      at: (20, 0), later: 17 * 3600),
    Life(
      name: "autumn, later", date: DateComponents(year: 2026, month: 10, day: 31),
      at: (20, 0), later: 1800),
    // Opened again before anything has locked there.
    Life(
      name: "flown west", command: .skipTonight, at: (17, 0), later: 4 * 3600,
      zone: "America/Vancouver"),
    Life(
      name: "flown east", command: .skipTonight, at: (13, 0), later: 3 * 3600,
      zone: "Europe/London"),
    Life(
      name: "flown far", command: .skipTonight, at: (9, 0), later: 8 * 3600, zone: "Asia/Tokyo"),
    Life(
      name: "flown far, usual again", before: .skipTonight, command: .useUsualTonight, at: (9, 0),
      later: 8 * 3600, zone: "Asia/Tokyo"),
  ]

  private func start(_ life: Life) async -> Someone {
    let someone = await Someone.ready("tonight", hour: 13)
    if let date = life.date, let day = someone.iPhone.calendar.date(from: date) {
      someone.wait(until: day + 13 * 3600)
    }
    someone.wait(till: life.at.0, life.at.1)
    await someone.front()
    if let before = life.before {
      _ = await someone.host.carryOut(.send(.lock(before)))
      await someone.host.settled()
    }
    return someone
  }

  private func command(_ life: Life, _ someone: Someone) -> LockCommand {
    let lock = someone.status.span?.lock ?? someone.now
    return life.command ?? .lockLater(lock + 1800)
  }

  private func goOn(_ someone: Someone, _ life: Life) async -> [LockStatus] {
    someone.wait(until: someone.now + life.later)
    if let zone = life.zone { someone.iPhone.set { $0.zone = zone } }
    let next = await someone.reopened()
    var all = [next.status]
    // The next noon, and the evening and the night after it.
    for hour in [12, 21, 3] {
      next.wait(till: hour)
      await next.front()
      all.append(next.status)
    }
    return all
  }

  @Test(arguments: lives) func aNoteEndsAsTheTapWouldHave(_ life: Life) async {
    let done = await start(life)
    _ = await done.host.carryOut(.send(.lock(command(life, done))))
    await done.host.settled()
    let left = await start(life)
    let asked = command(life, left)
    left.start.asked?.write(
      LockAsked([.init(asked, at: left.now, night: asked.night(left.status))]))
    let (one, other) = (await goOn(done, life), await goOn(left, life))
    #expect(one.map(\.span) == other.map(\.span))
    #expect(one.map { "\($0.state)" } == other.map { "\($0.state)" })
  }

  /// Someone skipped a night, took it back, and has skipped it again since the app came back.
  @Test func nothingLeftUndoesALaterChoice() async {
    let someone = await Someone.ready("tonight")
    _ = await someone.host.carryOut(.send(.lock(.skipTonight)))
    await someone.host.settled()
    let night = LockCommand.useUsualTonight.night(someone.status)
    let note = LockAsked([.init(.useUsualTonight, at: someone.now, night: night)])
    // The next evening, before the app is opened again, they skip from the Home Screen's button.
    someone.wait(hours: 23)
    await someone.front()
    _ = await someone.host.carryOut(.send(.lock(.skipTonight)))
    await someone.host.settled()
    let span = someone.status.span
    someone.start.asked?.write(note)
    let next = await someone.reopened()
    #expect(next.status.span == span)
  }

  // MARK: Two openings

  /// An opening that the lock is slow for, closed by the person. Nothing crashed.
  private func openAndClose(_ someone: Someone) async -> Someone {
    let iPhone = someone.iPhone.asItIs()
    iPhone.startCounting()
    iPhone.stick(.lockWait)
    let next = Someone(on: iPhone)
    next.now = someone.now + 60
    let opening = Task { await next.launch() }
    await Someone.until { iPhone.pace.withLock { $0.count(.lockWait) } > 0 }
    let left = iPhone.asItIs()
    left.stick()
    iPhone.stick()
    await opening.value
    let after = Someone(on: left)
    after.now = next.now
    return after
  }

  @Test func twoSlowOpeningsLoseNothingSilently() async {
    let someone = await Someone.ready("tonight")
    let times = UsualHours(every: .init(lock: TimeOfDay(21, 30), unlock: TimeOfDay(6, 15)))
    someone.start.asked?.write(
      LockAsked([
        .init(.setRules(NightRules(unlocksAWeek: 5)), at: someone.now),
        .init(.setUsual(times), at: someone.now),
      ]))
    let last = await openAndClose(await openAndClose(someone))
    await last.launch()
    await last.host.settled()
    let now = last.host.snapshot()
    #expect((now.usual == times && now.rules.unlocksAWeek == 5) || now.refusalSaid != nil)
  }

  // MARK: After a restart

  /// iPhone restarted and opens the app by itself before anyone has unlocked it. The lock's files can be
  /// read then, and the app's own can't. The person unlocks it, and the same app comes to the front.
  @Test(arguments: [false, true]) func whatWasAskedOutlastsARestart(_ tapsMore: Bool) async {
    let someone = await Someone.ready("tonight")
    someone.start.asked?.write(
      LockAsked([.init(.setRules(NightRules(unlocksAWeek: 5)), at: someone.now)]))
    let iPhone = someone.iPhone.asItIs()
    iPhone.set { $0.isFolderSealed = true }
    let next = Someone(on: iPhone)
    next.now = someone.now + 600
    await next.launch()
    iPhone.set { $0.isFolderSealed = false }
    await next.front()
    await next.host.settled()
    if tapsMore {
      _ = await next.host.carryOut(.send(.lock(.skipTonight)))
      await next.host.settled()
    }
    let last = await next.reopened()
    let now = last.host.snapshot()
    #expect(now.rules.unlocksAWeek == 5 || now.refusalSaid != nil)
  }
}
