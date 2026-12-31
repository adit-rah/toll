import Foundation
import Promises
import StandIns
import Testing

@testable import SetupPages

/// What the pages say of a lock that's there already, while none comes tonight.
@Suite struct LockTruthTests {
  private static let off: [LockState] = [
    .broken(.accessOff), .broken(.appsGone), .broken(.timersRefused), .broken(.filesUnusable),
    .skipped, .away, .paused(.ill, until: nil), .paused(.away, until: .distantFuture),
  ]
  private static let timePages: [PageID] = [.foundTimes, .typeTimes, .weekendTimes, .intoBed]

  private static func says(_ page: PageID, _ state: LockState, at time: TimeOfDay) -> [String] {
    let now = Snapshot.standIn(at: time, state: state)
    return Setup.page(page, Setup.start(page, now), now).says
  }

  @Test(arguments: off) func noTimeIsPromisedWhileNoneComes(_ state: LockState) {
    for page in Self.timePages {
      #expect(
        !Self.says(page, state, at: .init(18, 20)).contains {
          $0.contains("will lock") || $0.contains("before you sleep")
        })
    }
    let plan = Self.says(.firstPlan, state, at: .init(18, 20))
    #expect(!plan.contains { $0.contains("apps lock") }, "\(plan)")
    #expect(!plan.contains { $0.contains("before the lock") }, "\(plan)")
    let late = Self.says(.pastLock, state, at: .init(1, 14))
    #expect(!late.contains { $0.contains("your lock time") }, "\(late)")
  }

  @Test func theyAreSaidWhileOneComes() {
    #expect(
      Self.says(.foundTimes, .open, at: .init(18, 20)).contains {
        $0.contains("will lock") || $0.contains("before you sleep")
      })
    #expect(Self.says(.firstPlan, .open, at: .init(18, 20)).contains("6 apps lock"))
  }

  /// A padlock on a card says apps are locked, once there's a lock.
  @Test func thePadlockIsOnlyDrawnBeforeTheFirstLock() {
    func drawn(_ state: LockState) -> Bool {
      let now = Snapshot.standIn(at: .init(18, 20), state: state)
      return Setup.page(.firstPlan, Setup.start(.firstPlan, now), now).parts.contains {
        if case .bigTime(_, _, _, let locked, _) = $0 { locked } else { false }
      }
    }
    #expect(drawn(.notSetUp(.times)) && drawn(.paused(.chosen, until: nil)))
    #expect(!drawn(.open) && !drawn(.skipped))
  }

  /// The button is offered while the lock is held back, so it has to do what it says then too.
  @Test(arguments: [
    LockCommand.pause(.ill, until: nil), .pause(.away, until: .distantFuture), .skipTonight,
  ])
  func lockNowLocksForAsLongAsItSaysWhileHeldBack(_ held: LockCommand) async throws {
    let phone = await AgainTests.phone()
    _ = await phone.lock.send(held, at: phone.now)
    phone.go(8, 1, 14)
    phone.lock.opened(at: phone.now)
    phone.page = .pastLock
    phone.state = Setup.start(.pastLock, phone.snapshot)
    #expect(phone.drawn.main?.label.text == "Lock now until 7:00\u{a0}am", "\(phone.drawn.says)")
    #expect(!phone.snapshot.lock.isLocked)
    await phone.tap("lock-now")
    #expect(phone.snapshot.lock.isLocked)
    let unlock = try #require(phone.snapshot.lock.span?.unlock)
    #expect(phone.snapshot.clock(unlock) == TimeOfDay(7))
  }

  /// Tonight's lock may have begun without them, and then it wouldn't take another.
  @Test func lockNowIsNotOfferedWhileAway() {
    let now = Snapshot.standIn(at: .init(1, 14), state: .away)
    var state = Setup.start(.pastLock, now)
    #expect(Setup.page(.pastLock, state, now).main?.id == "tomorrow")
    let steps = Setup.tap(.tap("lock-now"), on: .pastLock, &state, now)
    #expect(
      !steps.contains {
        switch $0 {
        case .send(.lock), .go: true
        default: false
        }
      }, "\(steps)")
  }
}
