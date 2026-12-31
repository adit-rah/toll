import Foundation
import Pages
import Promises
import ScreenCheck
import StandIns
import Testing
import Words

@testable import FreeTimePages

/// An evening with free time from 9:30 to 10:30 and a lock at `lock`.
private func evening(at time: TimeOfDay = .init(21, 45), lock: TimeOfDay = .init(23, 10))
  -> Snapshot
{
  var now = Snapshot.standIn(at: time)
  let night = now.night
  let locks = night.date(at: lock, in: now.calendar)!
  let line = { (kind: PlanLineKind, at: Date, ends: Date?) in
    Tonight.Moment(
      PlanLine(kind, at: .init(0), reason: .beforeLock(minutes: 40)), at: at, ends: ends)
  }
  let free = DateInterval(
    start: locks.addingTimeInterval(-6000), end: locks.addingTimeInterval(-2400))
  now.tonight = Tonight(
    night: night,
    lines: [line(.freeTime, free.start, free.end), line(.lock, locks, nil)])
  now.freeTime = free
  now.lock = LockStatus(.open, span: nil, apps: 6, unlocksLeft: 3, version: 1)
  return now
}

@Suite struct FreeTimeFlowTests {
  private func save(after steps: [PageInput], _ now: Snapshot) -> [PageStep] {
    var state = FreeTimeFlow.start(.freeTime, now)
    for input in steps { _ = FreeTimeFlow.tap(input, on: .freeTime, &state, now) }
    return FreeTimeFlow.tap(.tap("save"), on: .freeTime, &state, now)
  }

  @Test func nothingIsWrongOnAnyPage() {
    #expect(Robot(FreeTimeFlow.self).faults == [])
    #expect(WordCheck.findings(in: FreeTimeWords.self).isEmpty)
  }

  @Test(arguments: [TimeOfDay(23, 10), .init(0, 20), .init(2, 30)])
  func itCannotBeMovedPastTheLock(_ lock: TimeOfDay) {
    let now = evening(at: lock.adding(-90), lock: lock)
    let later = [PageInput](repeating: .step("ends", 1), count: 80)
    #expect(
      save(after: later, now) == [
        .send(.plan(.setLine(.freeTime, lock.adding(-100), ends: lock))), .close,
      ])
    let earlier = [PageInput](repeating: .step("starts", -1), count: 80)
    #expect(
      save(after: earlier, now).first
        == .send(.plan(.setLine(.freeTime, lock.adding(-300), ends: lock.adding(-40)))))
  }

  @Test func itAlwaysHasSomeLength() {
    let now = evening()
    let squeezed = [PageInput](repeating: .step("starts", 1), count: 40)
    let lock = TimeOfDay(23, 10)
    #expect(
      save(after: squeezed, now).first
        == .send(.plan(.setLine(.freeTime, lock.adding(-50), ends: lock.adding(-40)))))
  }

  @Test func atItsLimitATimeSaysWhy() {
    let now = evening()
    func whys(after steps: [PageInput]) -> [String?] {
      var state = FreeTimeFlow.State()
      for input in steps { _ = FreeTimeFlow.tap(input, on: .freeTime, &state, now) }
      return FreeTimeFlow.page(.freeTime, state, now).parts.flatMap { part in
        if case .steppers(let steppers) = part { steppers.map(\.why?.text) } else { [String?]() }
      }
    }
    let late = "Latest"
    let early = "Earliest"
    #expect(whys(after: []) == [nil, nil])
    #expect(whys(after: .init(repeating: .step("ends", 1), count: 8)) == [nil, late])
    #expect(whys(after: .init(repeating: .step("starts", -1), count: 40)) == [early, nil])
    #expect(whys(after: .init(repeating: .step("starts", 1), count: 10)) == [late, early])
  }

  /// The plan shows its time then too, so the page behind it has to be able to change it.
  @Test(arguments: [LockState.notSetUp(.access), .skipped, .paused(.chosen, until: nil), .away])
  func whileNoLockIsComingItCanStillBeChangedAndNoLockIsPromised(_ state: LockState) {
    var now = evening()
    now.lock = LockStatus(state, span: nil, apps: 6, unlocksLeft: 3, version: 1)
    let page = FreeTimeFlow.page(.freeTime, .init(), now)
    #expect(page.title?.text == "When do you want free time?")
    #expect(!String(describing: page).contains("Apps lock"))
    #expect(
      save(after: [.step("ends", 1)], now) == [
        .send(.plan(.setLine(.freeTime, .init(21, 30), ends: .init(22, 35)))), .close,
      ])
    #expect(FreeTimeFlow.page(.addFreeTime, .init(), now).taps(at: now.now) == [.tap("end")])
  }

  @Test func freeTimeThatIsOnCanBeEndedEvenWithNothingToAdd() {
    var now = evening()
    var state = FreeTimeFlow.State()
    now.freeTime = DateInterval(start: now.now, end: FreeTimeFlow.lock(now)!)
    #expect(FreeTimeFlow.page(.addFreeTime, state, now).taps(at: now.now) == [.tap("end")])
    #expect(
      FreeTimeFlow.tap(.tap("end"), on: .addFreeTime, &state, now) == [
        .send(.evening(.endFreeTime)), .close,
      ])
    now.freeTime = nil
    #expect(FreeTimeFlow.tap(.tap("end"), on: .addFreeTime, &state, now) == [])
  }

  @Test func onlyWhatEndsByTheLockCanBeAdded() {
    let now = evening()
    var state = FreeTimeFlow.State()
    let page = FreeTimeFlow.page(.addFreeTime, state, now)
    #expect(
      page.taps(at: now.now) == [
        .tap("end"), .choose("add", "10"), .choose("add", "20"), .choose("add", "30"),
      ])
    #expect(
      FreeTimeFlow.tap(.choose("add", "20"), on: .addFreeTime, &state, now) == [
        .send(.evening(.addFreeTime(minutes: 20))), .close,
      ])
    var near = evening()
    near.freeTime = DateInterval(
      start: near.now, end: FreeTimeFlow.lock(near)!.addingTimeInterval(-15 * 60))
    #expect(
      FreeTimeFlow.page(.addFreeTime, state, near).taps(at: near.now) == [
        .tap("end"), .choose("add", "10"),
      ])
    near.freeTime = nil
    #expect(FreeTimeFlow.page(.addFreeTime, state, near).taps(at: near.now) == [])
    #expect(FreeTimeFlow.tap(.choose("add", "10"), on: .addFreeTime, &state, near) == [])
  }
}

/// Free time holds nothing back from a call or a message, and the page says so.
@Test func freeTimeSaysItCannotBlockCalls() {
  let now = evening()
  let page = FreeTimeFlow.page(.freeTime, FreeTimeFlow.start(.freeTime, now), now)
  #expect(page.parts.contains(.note(FreeTimeWords().cannotBlock)))
  #expect(FreeTimeWords().cannotBlock.text.contains("can’t block calls or messages."))
}
