import Foundation
import Promises
import Synchronization
import Testing

@testable import SavedFiles
@testable import Start

private let now = Date(timeIntervalSince1970: 1_798_140_000)
private let calendar: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
  return calendar
}()

/// The app's start over the lock's own rules.
@Suite struct LockJoinTests {
  private var newPhone: Phone {
    var phone = Phone()
    phone.isEarlier = false
    phone.earlier = .nothing
    return phone
  }

  private func pretend(_ lock: MadeLock, _ phone: Phone) -> PretendStart {
    PretendStart(
      phone, real: lock, onDelete: { await forgetting(lock, at: $0) },
      onOpenEverything: { lock.openEverything() })
  }

  /// A lock that's set up and has apps shut.
  private func shutLock(_ starter: Starter, _ lock: MadeLock) async throws -> any LockPart {
    let seat = try #require(await starter.start(at: now, in: calendar).lock)
    let hours = UsualHours(every: .init(lock: TimeOfDay(20, 0), unlock: TimeOfDay(6, 0)))
    _ = await seat.send(.setUsual(hours), at: now)
    _ = await seat.send(.lockNow(from: .app), at: now)
    try #require(lock.isShut)
    return seat
  }

  @Test func deletingOpensAppsAndLeavesNothingOfTheLocks() async throws {
    let lock = MadeLock(calendar)
    let phone = pretend(lock, newPhone)
    let starter = Starter(phone)
    _ = try await shutLock(starter, lock)

    _ = await starter.deleteEverything(at: now, in: calendar)
    #expect(!lock.isShut)
    // Afterwards the lock begins again with nothing, and nothing is set up.
    #expect(lock.usual() == nil && lock.begins.count == 4)
  }

  @Test(.timeLimit(.minutes(3))) func urgentOpensAppsWhileAPartOfTheStartHangs() async throws {
    let lock = MadeLock(calendar)
    let starter = Starter(pretend(lock, newPhone))
    _ = try await shutLock(starter, lock)

    var hung = newPhone
    hung.friendsTakes = .seconds(60)
    let again = Starter(pretend(lock, hung))
    let seat = try #require(await again.start(at: now, in: calendar).lock)
    _ = await seat.send(.unlock(.urgent), at: now)
    #expect(!lock.isShut)
  }

  @Test func aDeletionWaitsForABeginThatIsUnderWay() async throws {
    let lock = MadeLock(calendar)
    let gate = Gate()
    lock.holdsBegins(at: gate)
    let phone = pretend(lock, newPhone)
    let starter = Starter(phone, patience: .milliseconds(20))
    let first = Task { await starter.start(at: now, in: calendar) }
    while lock.begins.isEmpty { await Task.yield() }

    let deletion = Task { await starter.deleteEverything(at: now, in: calendar) }
    // Apps are opened before the deletion settles down to wait.
    while !phone.asked.contains("open everything") { await Task.yield() }
    // Time for one that wouldn't wait to get to the files. A slow machine can only miss that, never
    // fail for it.
    try await Task.sleep(for: .milliseconds(100))
    #expect(lock.begins == ["begin"])
    #expect(phone.begunWhenDeleted.isEmpty)
    gate.open()

    _ = await deletion.value
    _ = await first.value
    // The old one was over before anything was erased; the next is the one after it.
    #expect(lock.begins == ["begin", "begun", "begin", "begun"])
    #expect(phone.begunWhenDeleted == ["begin", "begun"])
  }

  @Test func aLockThatLostItsFileIsNotFirstAndWhatWasLostStaysSaid() async throws {
    var lost = Phone()
    lost.earlier = .lost
    let lock = MadeLock(calendar)
    let phone = pretend(lock, lost)
    let starter = Starter(phone)
    #expect(await starter.start(at: now, in: calendar).off.contains(.handOver))
    // It began, so nothing asks the earlier file again, and it's still said until it's seen.
    #expect(!lock.isFirstTime)
    #expect(await starter.start(at: now, in: calendar).off.contains(.handOver))
    lock.loseTheBook()
    #expect(!lock.isFirstTime)
    await starter.sawLost()
    #expect(await !starter.start(at: now, in: calendar).off.contains(.handOver))
  }
}

/// What iPhone's side is given for a deletion's lock step.
@Suite struct LockDeletionTests {
  @Test func theLockIsToldToDeleteEverythingAndGivenNoMark() async {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let made = Mutex<[String?]>([])
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = .gmt
    let lock = MadeLock(utc)
    await lock.begin(with: .nothing, nights: [], at: now)
    #expect(!lock.leftovers.isEmpty)
    let phone = AppLock(
      make: { mark in
        made.withLock { $0.append(mark) }
        return lock
      }, openAll: {}, wayOut: { _, _, _ in nil })
    await phone.forget(at: now)
    #expect(made.withLock { $0 } == [nil])
    #expect(lock.leftovers.isEmpty)
    #expect(!lock.isShut)
  }
}
