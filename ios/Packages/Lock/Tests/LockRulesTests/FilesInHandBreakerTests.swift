import Foundation
import Promises
import Synchronization
import Testing

@testable import LockDevice
@testable import LockRules

/// Whoever has the lock's files holds up every other program. So nobody asks Screen Time anything with them in
/// hand, and someone who's let out while a file is stuck is out.
@Suite(.serialized) struct FilesInHandBreakerTests {
  @Test func screenTimeIsNeverAskedWithTheFilesInHand() async throws {
    var wrong: [String] = []
    for hour in [0.5, 2.5, 7, 9.7, 17.05] {
      let (base, _, day) = try await StaleMemoryBreakerTests.setUp()
      let now = base.goes(to: day + hour * 3600)
      let isHeld = Mutex(false)
      let bad = Mutex(0)
      base.hangs.now = { _ in if isHeld.withLock({ $0 }) { bad.withLock { $0 += 1 } } }
      let access: @Sendable () -> Access = { base.within { $0.access } }
      func program(_ isApp: Bool) -> LockHere {
        LockHere.madeUp(
          phone: nil, access: isApp ? access : nil, lastBook: isApp ? LastBook(base.used) : nil,
          alone: { body in
            isHeld.withLock { $0 = true }
            body()
            isHeld.withLock { $0 = false }
          },
          make: { (known: PhoneLock.Known, last: LastBook?) -> PhoneLock? in
            PhoneLock(
              base, base, in: .current, known, lastBook: last,
              clock: { base.within { $0.now } })
          })
      }
      let commands: [LockCommand?] = [
        nil, .lockNow(from: .app), .undo(from: .app), .unlock(.fiveMinutes), .unlock(.urgent),
        .lockAgain, .unlockForHelp, .imUp, .skipTonight, .useUsualTonight,
        .choose(AppChoice(data: Data([3]), count: 2)), .setRules(NightRules(unlocksAWeek: 1)),
        .deleteEverything, nil,
      ]
      for saved in [FakePhone.Saved.book, .unreadable, .nothing] {
        for canWrite in [true, false] {
          for isApp in [true, false] {
            let lock = program(isApp)
            for command in commands {
              base.within {
                if saved != .book { $0.saved = saved }
                $0.canWrite = canWrite
              }
              await lock.ask(command, isApp ? .app : .tap, at: now)
              await lock.isDone()
              let count = bad.withLock { bad in
                defer { bad = 0 }
                return bad
              }
              if count > 0 { wrong.append("\(command as Any), \(saved), \(canWrite), \(isApp)") }
            }
          }
        }
      }
    }
    #expect(wrong.isEmpty, "\(wrong.count): \(wrong.prefix(6))")
  }

  private struct Night {
    let phone: CountedPhone
    let (slow, other): (SlowProgram, SlowProgram)
    let (app, button): (LockHere, LockHere)
    let now: Date
    init() async throws {
      let (phone, _, day) = try await StaleMemoryBreakerTests.setUp()
      self.phone = phone
      let turn = OneAtATime()
      (slow, other) = (SlowProgram(phone), SlowProgram(phone))
      app = slow.here(isApp: true) { turn.alone($0) }
      button = other.here(isApp: false) { turn.alone($0) }
      now = phone.goes(to: day + 9 * 3600 + 2400)
      await app.ask(nil, at: now)
      #expect(phone.within { !$0.shields.isEmpty })
    }
    var isShut: Bool { phone.within { !$0.shields.isEmpty } }
    func use(_ lock: LockHere, for minutes: Int) async {
      for _ in 0..<minutes {
        let now = phone.goes(to: phone.within { $0.now } + 60)
        for call in phone.within({ $0.calls(at: now) }) { await lock.ask(nil, call, at: now) }
      }
    }
  }

  /// A file is being written and that never ends, in the app or in another program. The way out that asks no
  /// file opens apps all the same, and they stay open once it's written after all.
  @Test(arguments: [LockFiles.book, LockFiles.spare, LockFiles.looking], [true, false])
  func outWhileAFileIsStuck(_ name: String, isInTheApp: Bool) async throws {
    let all = try await Night()
    let gate = Gate()
    defer { gate.open() }
    let (stuck, program) = isInTheApp ? (all.app, all.slow) : (all.button, all.other)
    program.holds(.put(name), gate)
    let look = Task { await stuck.ask(nil, .place, at: all.now) }
    #expect(await gate.isReached())
    let (phone, now) = (all.phone, all.now)
    // The lock is asked first, as the app does.
    let tap = Task { await all.app.ask(.unlock(.urgent), at: now) }
    let isOut = await isDoneAnyway {
      await onAThread {
        _ = BareWayOut(phone, disk: { phone }).open(at: now, in: .current)
      }
    }
    #expect(isOut && !all.isShut)
    phone.goes(to: now + 60)
    gate.open()
    _ = await look.value
    #expect(await tap.value?.refusal == nil)
    await all.app.isDone()
    #expect(!all.isShut, "shut again once it was written")
    await all.use(all.button, for: 3)
    #expect(!all.isShut)
    await all.use(all.button, for: 3)
    #expect(all.isShut, "not locked again after the 5 minutes")
  }

  /// "It's urgent" on a locked app has only the lock to ask. A stuck file mustn't keep them in.
  @Test func theMenuOfALockedAppWhileAFileIsStuck() async throws {
    let all = try await Night()
    let gate = Gate()
    defer { gate.open() }
    all.slow.holds(.put(LockFiles.book), gate)
    let look = Task { await all.app.ask(nil, at: all.now) }
    #expect(await gate.isReached())
    let tap = Task { await all.button.ask(.unlock(.urgent), .tap, at: all.now) }
    try await Task.sleep(for: .seconds(5))
    #expect(!all.isShut, "still locked 5 seconds after 'It's urgent'")
    gate.open()
    _ = await look.value
    _ = await tap.value
    #expect(!all.isShut)
  }

  /// The same, and the file is written only after a minute. They're out within seconds and stay out for the whole
  /// 5 minutes, and then apps lock again.
  @Test(arguments: [LockFiles.book, LockFiles.spare, LockFiles.looking])
  func theMenuWhenItIsWrittenAMinuteLater(_ name: String) async throws {
    let all = try await Night()
    let gate = Gate()
    defer { gate.open() }
    all.slow.holds(.put(name), gate)
    let look = Task { await all.app.ask(nil, .place, at: all.now) }
    #expect(await gate.isReached())
    let tap = Task { await all.button.ask(.unlock(.urgent), .tap, at: all.now) }
    let began = ContinuousClock.now
    while all.isShut, ContinuousClock.now - began < .seconds(20) {
      try await Task.sleep(for: .seconds(0.05))
    }
    #expect(!all.isShut, "still locked 20 seconds after 'It's urgent'")
    #expect(await tap.value?.refusal == nil)
    all.phone.goes(to: all.now + 60)
    gate.open()
    _ = await look.value
    await all.app.isDone()
    #expect(!all.isShut, "shut again once it was written")
    await all.use(all.button, for: 3)
    #expect(!all.isShut)
    await all.use(all.button, for: 3)
    #expect(all.isShut, "not locked again after the 5 minutes")
  }
}
