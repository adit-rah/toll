import Foundation
import Promises
import Synchronization
import Testing

@testable import Start

private let now = Date(timeIntervalSince1970: 1_798_140_000)
private let calendar = Calendar(identifier: .gregorian)

private struct NoPhone: AskingPhone {
  func ask(_ question: SystemQuestion) async -> Bool? { nil }
  func call(_ number: String) async -> Bool { false }
  func text(_ number: String) async -> Bool { false }
  func open(_ link: URL) async -> Bool { false }
  func share(_ shared: Shared) async {}
}

/// "It's urgent" when the app has no lock to ask.
@MainActor struct OpenAnywayTests {
  private func host(_ pretend: PretendStart) async -> AppHost {
    let host = AppHost(
      Starter(pretend), phone: NoPhone(), keepers: [], sky: .toronto, clock: { now },
      calendar: { calendar })
    await host.refresh()
    return host
  }

  private func noLock(takesTimers: Bool = true, waits: Gate? = nil) -> PretendStart {
    var phone = Phone()
    phone.seat = .none
    phone.takesTimers = takesTimers
    phone.wayOutWaits = waits
    return PretendStart(phone)
  }

  /// Never with nothing that locks them again, as only a deletion may.
  @Test(arguments: [true, false]) func iPhoneIsAskedForTheTimer(isFromOutside: Bool) async {
    let phone = noLock()
    let host = await host(phone)
    if isFromOutside {
      await host.carryOut(fromOutside: .lock(.unlock(.urgent)))
    } else {
      _ = await host.carryOut(.send(.lock(.unlock(.urgent))))
    }
    #expect(phone.asked.contains("open anyway") && !phone.asked.contains("open everything"))
    #expect(!host.snapshot().lock.hasNoTimerToLock)
  }

  @Test func aTimerThatIPhoneRefusesIsSaid() async {
    let host = await host(noLock(takesTimers: false))
    #expect(!host.snapshot().lock.hasNoTimerToLock)
    _ = await host.carryOut(.send(.lock(.unlock(.urgent))))
    #expect(host.snapshot().lock.hasNoTimerToLock)
    // Coming back to the app changes nothing about it.
    await host.refresh()
    #expect(host.snapshot().lock.hasNoTimerToLock)
  }

  /// The page goes on, and promises nothing.
  @Test func anIPhoneThatNeverAnswersIsntWaitedForForever() async {
    let gate = Gate()
    let host = await host(noLock(waits: gate))
    let began = ContinuousClock.now
    _ = await host.carryOut(.send(.lock(.unlock(.urgent))))
    #expect(ContinuousClock.now - began < openingPatience + .seconds(20))
    #expect(host.snapshot().lock.hasNoTimerToLock)
    gate.open()
  }

  /// A timer that's left behind would be all there is of a lock.
  @Test func noTimerIsSetWhileEverythingIsBeingDeleted() async {
    let (begun, end) = (Gate(), Gate())
    var phone = Phone()
    phone.seat = .none
    let pretend = PretendStart(
      phone,
      onDelete: { _ in
        begun.open()
        await end.wait()
      })
    let starter = Starter(pretend)
    _ = await starter.start(at: now, in: calendar)
    let deletion = Task { await starter.deleteEverything(at: now, in: calendar) }
    await begun.wait()
    #expect(await starter.openAnyway(.unlock(.urgent), at: now, in: calendar) == nil)
    #expect(pretend.asked.contains("open everything") && !pretend.asked.contains("open anyway"))
    end.open()
    _ = await deletion.value
    #expect(await starter.openAnyway(.unlock(.urgent), at: now, in: calendar) == now + 300)
  }

  /// It may wait for iPhone, and the page mustn't.
  @Test func theLocksWayOutIsAskedAwayFromThePage() async {
    let wasOnMain = Mutex<Bool?>(nil)
    let lock = AppLock(
      make: { _ in fatalError("nobody asks for the lock") }, openAll: {},
      wayOut: { _, now, _ in
        wasOnMain.withLock { $0 = Thread.isMainThread }
        return now + 300
      })
    #expect(await lock.openAnyway(.unlock(.urgent), at: now, in: calendar) == now + 300)
    #expect(wasOnMain.withLock { $0 } == false)
  }
}
