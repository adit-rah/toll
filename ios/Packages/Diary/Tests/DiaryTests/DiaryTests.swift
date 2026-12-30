import Foundation
import Pages
import Promises
import Testing

@testable import Diary

@Suite @MainActor struct DiaryTests {
  let clock = Clock()

  @Test func theOldestStepsMakeRoom() {
    let diary = clock.diary()
    for index in 1...(Diary.most + 7) { diary.add { _ in "step \(index)" } }
    #expect(diary.lines().dropped == 7)
    #expect(diary.said.count == Diary.most && diary.said.first == "step 8")
  }

  /// What the page gets back is what the app answered, whatever is noted of it.
  private func carry(
    _ step: PageStep, _ answer: PageInput? = nil, before: LockStatus? = nil,
    after edit: (inout Snapshot) -> Void = { _ in }, lock: LockStatus? = nil
  ) async -> String? {
    let diary = clock.diary()
    diary.look(at: snapshot(at: clock.now, before))
    var after = snapshot(at: clock.now, lock ?? before)
    edit(&after)
    let got = await diary.around(step, { after }, carry: { answer })
    #expect(got == answer)
    return diary.said.last
  }

  @Test func eachCommandSaysWhatCameOfIt() async {
    let lockNow = PageStep.send(.lock(.lockNow(from: .app)))
    #expect(await carry(lockNow) == "send lock.lockNow: done")
    #expect(await carry(lockNow, .failed(lockNow)) == "send lock.lockNow: nobody took it")
    let refused = await carry(lockNow) {
      $0.facts[FactKey<LockAnswer.Refusal>("lock.refused")] = Fact(
        .tooEarly, source: .told, asOf: $0.now)
    }
    #expect(refused == "send lock.lockNow: refused, tooEarly")
    // One from a minute ago is still on the page.
    let earlier = await carry(lockNow) {
      $0.facts[FactKey<LockAnswer.Refusal>("lock.refused")] = Fact(
        .tooEarly, source: .told, asOf: $0.now - 50)
    }
    #expect(earlier == "send lock.lockNow: done")
    func locked(_ waiting: Waiting?) -> LockStatus {
      LockStatus(
        .locked(Locked(since: clock.now)), span: nil, apps: 3, unlocksLeft: 3, version: 1,
        waiting: waiting)
    }
    let usual = PageStep.send(.lock(.pause(.chosen, until: nil)))
    let kept = await carry(usual, before: locked(nil), lock: locked(.pause(.chosen, until: nil)))
    #expect(kept == "send lock.pause: from the morning")
    #expect(
      await carry(.ask(.alarms), .answered(.alarms, false)) == "ask alarms: no")
    #expect(await carry(.call(secret), .failed(.call(secret))) == "call: couldn't")
    #expect(await carry(.stopListening, .heard(secret)) == "stop listening: heard something")
  }

  /// As a tap that froze the app would.
  @Test func aCommandThatNeverComesBackIsNotFinished() async {
    let diary = clock.diary()
    let step = PageStep.send(.lock(.lockNow(from: .app)))
    var during: [String] = []
    _ = await diary.around(
      step, { snapshot(at: clock.now) },
      carry: {
        during = diary.said
        return nil
      })
    #expect(during == ["send lock.lockNow: not finished"])
  }

  @Test func deletingEverythingEmptiesItFirst() async {
    let diary = clock.diary()
    diary.note(.started)
    var during: [String] = []
    _ = await diary.around(
      .send(.lock(.deleteEverything)), { snapshot(at: clock.now) },
      carry: {
        during = diary.said
        return nil
      })
    #expect(during == ["send lock.deleteEverything: not finished"])
  }

  @Test func aCommandFromAWidgetHasTheLocksOwnAnswer() {
    let diary = clock.diary()
    let lock = snapshot(at: clock.now).lock
    diary.outside(.lock(.imUp), .refused(.notLocked, lock))
    diary.outside(.lock(.imUp), .fromMorning(lock))
    diary.outside(.answer(message: secret, .yes), nil)
    #expect(
      diary.said == [
        "from outside: lock.imUp: refused, notLocked", "from outside: lock.imUp: from the morning",
        "from outside: answer: sent",
      ])
  }
}
