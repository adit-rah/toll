import Foundation
import Promises
import Synchronization
import Testing

@testable import SavedFiles
@testable import Start

private let now = Date(timeIntervalSince1970: 1_798_140_000)
private let calendar = Calendar(identifier: .gregorian)

/// A lock whose file another program takes and gives back.
private final class LentLock: StartingLock {
  private let lock: PretendLock
  let isHeld: Mutex<Bool>

  init(_ phone: PretendStart, isHeld: Bool) {
    lock = PretendLock(phone)
    self.isHeld = Mutex(isHeld)
  }

  private func wait() async {
    while isHeld.withLock({ $0 }) { try? await Task.sleep(for: .milliseconds(5)) }
  }
  var isFirstTime: Bool { lock.isFirstTime }
  func begin(with start: Beginning, nights: [NightRecord], at now: Date) async {
    await wait()
    await lock.begin(with: start, nights: nights, at: now)
  }
  func whenChanged(_ hears: @escaping @Sendable () -> Void) {}
  func look(at now: Date) async {
    await wait()
    await lock.look(at: now)
  }
  func status(at now: Date) -> LockStatus { lock.status(at: now) }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    await lock.send(command, at: now)
  }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer { lock.would(command, at: now) }
  func nights() -> [NightRecord] { lock.nights() }
  func usual() -> UsualHours? { lock.usual() }
  func rules() -> NightRules { lock.rules() }
  func daytime() -> [DaytimeLock] { lock.daytime() }
  func places() -> [SavedPlace] { lock.places() }
}

private struct Deaf: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}

// Timed: the start gives each part the app's own half a second here, which a busy computer uses up.
/// While the lock waits for its file the app says so, guesses nothing and unlocks nothing.
@Suite struct LockPatienceTests {
  private func phone(held: Bool, _ edit: (inout Phone) -> Void = { _ in }) -> (
    PretendStart, LentLock
  ) {
    var phone = Phone()
    phone.isEarlier = false
    phone.earlier = .nothing
    phone.planFile = .aPlan
    edit(&phone)
    let lock = LentLock(PretendStart(phone), isHeld: held)
    return (PretendStart(phone, real: lock), lock)
  }

  @Test func nothingIsTakenForKnownAndNothingIsUnlocked() async throws {
    let (pretend, lock) = phone(held: true)
    let starter = Starter(pretend)
    let first = await starter.start(at: now, in: calendar)
    #expect(first.lock == nil && first.plan == nil && !first.maySetUp)
    #expect(first.reading == [.lock, .plan, .messages] && first.off.isEmpty)
    #expect(first.planState(at: now) == .reading)
    #expect(!pretend.asked.contains("open everything") && !pretend.asked.contains("plan"))

    lock.isHeld.withLock { $0 = false }
    let all = try #require(await starter.rest(at: now, in: calendar))
    #expect(all.lock != nil && all.plan != nil && all.reading.isEmpty && all.off.isEmpty)
    // The same one, waited for and not made again.
    #expect(pretend.asked.filter { $0 == "lock" }.count == 1)
    #expect(await starter.rest(at: now, in: calendar) == nil)
  }

  /// Back in the app later, with the file taken: what's on screen stays.
  @Test func aLockThatWasInStays() async {
    let (pretend, lock) = phone(held: false)
    let starter = Starter(pretend)
    #expect(await starter.start(at: now, in: calendar).lock != nil)
    lock.isHeld.withLock { $0 = true }
    let later = await starter.start(at: now + 60, in: calendar)
    #expect(later.lock != nil && later.plan != nil && later.reading.isEmpty)
    lock.isHeld.withLock { $0 = false }
    _ = await starter.rest(at: now + 60, in: calendar)
  }

  @MainActor @Test func theAppSaysThatItsStuckAndTryingAgainHelps() async {
    let (pretend, lock) = phone(held: true)
    let host = AppHost(
      Starter(pretend), phone: Deaf(), keepers: [], sky: .toronto, clock: { now },
      calendar: { calendar })
    await host.refresh()
    #expect(host.isStuck && !host.isKnown)
    host.waitAgain()
    #expect(!host.isStuck)
    await host.refresh()
    #expect(host.isStuck)
    lock.isHeld.withLock { $0 = false }
    await host.fillIn()
    #expect(!host.isStuck && host.isKnown && host.snapshot().plan != nil)
  }

  /// Only the plan is slow: nothing is said at first, and then it is.
  @MainActor @Test func aPlanThatTakesLongerIsSaidToo() async {
    let gate = Gate()
    let (pretend, _) = phone(held: false) { $0.planWaits = gate }
    let host = AppHost(
      Starter(pretend), phone: Deaf(), keepers: [], sky: .toronto, clock: { now },
      calendar: { calendar })
    await host.refresh()
    #expect(!host.isStuck && !host.isKnown)
    var saidStuck = false
    await host.fillIn {
      saidStuck = host.isStuck
      gate.open()
    }
    #expect(saidStuck && host.isKnown && !host.isStuck)
  }
}
