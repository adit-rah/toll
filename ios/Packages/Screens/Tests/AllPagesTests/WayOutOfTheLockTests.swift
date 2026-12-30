import CantSleepPages
import Foundation
import Pages
import Promises
import StageRules
import StandIns
import Testing

/// Every way to reach someone, whatever the lock is doing: it may begin before they've finished.
@MainActor @Suite struct WayOutOfTheLockTests {
  nonisolated static let states: [LockState] = {
    let now = Snapshot.standIn(at: TimeOfDay(1, 14)).now
    let soon = now.addingTimeInterval(5)
    return [
      .locked(Locked(since: now.addingTimeInterval(-600))), .waiting(opens: soon),
      .unlocked(.fiveMinutes, locksAgain: soon), .unlocked(.urgent, locksAgain: soon),
      .due, .overdue(since: now), .broken(.filesUnusable), .open, .skipped, .away,
    ]
  }()
  nonisolated static let ways: [(String, PageInput, PageStep)] = [
    ("America/Toronto", .tap("emergency"), .call("911")),
    ("America/Iqaluit", .tap("emergency"), .call("+18679791111")),
    ("America/Toronto", .tap("crisis-call"), .call("988")),
    ("America/Toronto", .tap("crisis-text"), .text("988")),
    ("America/Toronto", .tap("person"), .call("5550100")),
    ("Europe/Paris", .tap("person"), .call("5550100")),
    ("America/Toronto", .answered(.chooseContact, true), .call("5550101")),
  ]

  private func steps(_ input: PageInput, _ zone: String, _ state: LockState) -> [PageStep] {
    var person = People.losesTrack
    person.timeZone = zone
    var now = Snapshot.standIn(person, at: TimeOfDay(1, 14), state: state)
    now.own.callFirst = SomeoneToCall(name: "Maya", number: "5550100")
    now.own.justPicked = SomeoneToCall(name: "Sam", number: "5550101")
    var flow = CantSleepFlow.start(PageID("help"), now)
    return CantSleepFlow.tap(input, on: PageID("help"), &flow, now)
  }

  @Test(arguments: states) func appsAreOpenedFirst(_ state: LockState) {
    for (zone, input, way) in Self.ways {
      #expect(steps(input, zone, state) == [.send(.lock(.unlockForHelp)), way], "\(input)")
    }
    let link = steps(.tap("helpline"), "Europe/Paris", state)
    #expect(link.count == 2 && link.first == .send(.lock(.unlockForHelp)))
  }

  @Test(arguments: states) func aLockThatDoesntAnswerStopsNothing(_ state: LockState) async {
    for (zone, input, way) in Self.ways {
      let steps = steps(input, zone, state)
      var done: [PageStep] = []
      var stuck: [CheckedContinuation<Void, Never>] = []
      for index in steps.indices {
        _ = await WaysOut.carryOut(steps, at: index, patience: 0.001) { step in
          if case .send = step { await withCheckedContinuation { stuck.append($0) } }
          done.append(step)
          return nil
        }
      }
      #expect(done == [way], "\(input)")
      for one in stuck { one.resume() }
    }
  }
}
