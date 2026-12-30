import Foundation
import Promises
import Synchronization
import Testing

@testable import Trouble

let now = Date(timeIntervalSince1970: 1_798_140_000)

/// The lock and iPhone, each of which may be slow, wrong or stuck.
final class PretendDoor: BareDoor {
  struct Way: Sendable {
    var isLocked = true
    /// What the lock last wrote down.
    var isSavedShut = false
    /// What the lock says, whether it really opens them, and whether it ever answers.
    var lockSays: UrgentAnyway.Ended? = .unlocked
    var lockOpens = true
    var lockHangs = false
    var takesTimer = true
    var iPhoneHangs = false
    /// How long iPhone takes to be sure that it refuses the timer.
    var refusalTakes: TimeInterval = 0
  }
  let way: Mutex<Way>
  let calls = Mutex<[String]>([])
  init(_ way: Way = Way()) { self.way = Mutex(way) }

  private func call(_ name: String) -> Way {
    calls.withLock { $0.append(name) }
    return way.withLock { $0 }
  }
  private func hang() { Thread.sleep(forTimeInterval: 2) }

  func isSavedShut() -> Bool? { way.withLock { $0.isSavedShut } }
  func areAppsLocked() -> Bool {
    let way = call("look")
    if way.iPhoneHangs { hang() }
    return self.way.withLock { $0.isLocked }
  }
  func askTheLock(at now: Date) async -> UrgentAnyway.Ended? {
    let way = call("lock")
    // Without holding on to a thread that the other tests need.
    if way.lockHangs { try? await Task.sleep(for: .seconds(2)) }
    if way.lockOpens { self.way.withLock { $0.isLocked = false } }
    return way.lockSays
  }
  func openAnyway(at now: Date) -> Date? {
    let way = call("anyway")
    if way.iPhoneHangs { hang() }
    self.way.withLock { $0.isLocked = false }
    if !way.takesTimer { Thread.sleep(forTimeInterval: way.refusalTakes) }
    return way.takesTimer ? now.addingTimeInterval(300) : nil
  }
  var isLocked: Bool { way.withLock { $0.isLocked } }
  var asked: [String] { calls.withLock { $0 } }
}

/// Where the page is, which is where it's asked from.
@MainActor @Suite struct UrgentAnywayTests {
  private func open(_ way: PretendDoor.Way) async -> (UrgentAnyway.Ended, PretendDoor) {
    let door = PretendDoor(way)
    let ended = await UrgentAnyway(door, lockHas: 0.2, iPhoneHas: 0.2, openingHas: 0.4).open(
      at: now)
    return (ended, door)
  }

  @Test func theLockIsAskedAndDoesIt() async {
    let (ended, door) = await open(.init())
    #expect(ended == .unlocked && !door.isLocked && !door.asked.contains("anyway"))
  }

  @Test func theLocksOwnWordAboutTheTimerIsPassedOn() async {
    let (ended, door) = await open(.init(lockSays: .mayNotLock))
    #expect(ended == .mayNotLock && !door.asked.contains("anyway"))
  }

  /// Each way the lock can fail someone.
  @Test(arguments: [
    PretendDoor.Way(lockSays: nil, lockOpens: false),
    PretendDoor.Way(lockSays: .unlocked, lockOpens: false),
    PretendDoor.Way(lockOpens: false, lockHangs: true),
  ])
  func whenItDoesntAppsOpenAnyway(_ way: PretendDoor.Way) async {
    let (ended, door) = await open(way)
    #expect(ended == .unlocked && !door.isLocked && door.asked.contains("anyway"))
    var refused = way
    refused.takesTimer = false
    let (without, open) = await open(refused)
    #expect(without == .mayNotLock && !open.isLocked)
  }

  /// iPhone needs 3 seconds to refuse, and what it then says has to be heard.
  @Test func aSlowRefusalIsStillTold() async {
    let door = PretendDoor(
      .init(lockSays: nil, lockOpens: false, takesTimer: false, refusalTakes: 3))
    #expect(await UrgentAnyway(door).open(at: now) == .mayNotLock)
  }

  /// Nothing was locked, so nothing is opened or counted a second time.
  @Test func withNothingLockedNothingIsForced() async {
    let (ended, door) = await open(.init(isLocked: false, lockSays: nil, lockOpens: false))
    #expect(ended == .unlocked && !door.asked.contains("anyway"))
  }

  @Test func whenIPhoneItselfHangsNobodySaysTheyreOpen() async {
    let clock = ContinuousClock()
    var ended: UrgentAnyway.Ended?
    let took = await clock.measure {
      ended = await open(.init(lockOpens: false, lockHangs: true, iPhoneHangs: true)).0
    }
    #expect(ended == .cantTell && took < .seconds(1.5))
  }
}

@Suite struct SnagTests {
  private func snag(app: String = "1.0.39 (42)", iOS: String = "26.5", phone: String = "iPhone18,1")
    -> Snag
  { .didntOpen(times: 2, last: now, app: app, iOS: iOS, phone: phone) }

  @Test func whatItSaysOfThePhone() {
    let one = snag()
    #expect(one.app == "1.0.39 (42)" && one.iOS == "26.5" && one.phone == "iPhone18,1")
  }

  /// Whatever hands the wrong thing in, a name or a time never gets out.
  @Test(arguments: [
    "Sam’s iPhone", "iPhone18,1 Sam", "11:10 pm", "sam@example.com", "43.6532,-79.3832", "",
    "Instagram", "+14165550100", "1.0.39 (42) 23:10",
  ])
  func nothingOfAPersonsFits(_ said: String) {
    let one = snag(app: said, iOS: said, phone: said)
    #expect([one.app, one.iOS, one.phone] == Array(repeating: "Not known", count: 3))
  }
}
