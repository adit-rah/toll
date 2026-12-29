import Foundation
import Promises
import Testing

@testable import PlanEngine

/// Three quick taps, and the lock can't do one of them.
@Suite struct LateNoBreakerTests {
  private static func hours(_ lock: TimeOfDay, _ unlock: TimeOfDay) -> UsualHours {
    UsualHours(every: .init(lock: lock, unlock: unlock))
  }
  private static let taps: [PlanCommand] = [
    .setLine(.lock, TimeOfDay(23, 0), ends: nil),
    .setLine(.lock, TimeOfDay(22, 30), ends: nil),
    .setLine(.unlock, TimeOfDay(7, 30), ends: nil),
    .setLine(.dimLights, TimeOfDay(21, 0), ends: nil),
    .lockTimes(hours(TimeOfDay(23, 15), TimeOfDay(6, 45))),
    .usualTimes(asleep: TimeOfDay(23, 45), awake: TimeOfDay(7, 15), weekend: false),
  ]
  private static let three = taps.flatMap { one in
    taps.flatMap { two in taps.map { [one, two, $0] } }
  }

  /// The plan and the lock tell the same times for that night.
  private func agrees(_ world: World) -> Bool {
    let now = world.at(1, 14)
    guard let usual = world.lock.usual()?.byWeekday[world.night(1).weekday(in: world.calendar)],
      let lines = world.planner.plan(at: now)?.lines
    else { return false }
    let lock = lines.first { $0.kind == .lock }?.time
    let unlock = lines.first { $0.kind == .unlock }?.time
    return (lock == nil || lock == usual.lock) && (unlock == nil || unlock == usual.unlock)
  }

  private func story(_ world: World) -> String {
    let now = world.at(1, 14)
    let lines = world.planner.plan(at: now)?.lines ?? []
    let usual = world.lock.usual()?.byWeekday[world.night(1).weekday(in: world.calendar)]
    return "plan \(lines.map { "\($0.kind) \($0.time)" }) lock \(String(describing: usual))"
  }

  /// `refused` is which of the three. Nil for none.
  private func run(_ taps: [PlanCommand], refused: Int?) async -> World? {
    let world = World()
    _ = await world.setUp()
    var usual = world.lock.usual()
    var sent: [[LockCommand]] = []
    for (index, tap) in taps.enumerated() {
      let before = world.lock.sent.count
      _ = await world.planner.send(tap, at: world.at(1, 13) + Double(index))
      sent.append(Array(world.lock.sent.dropFirst(before)))
    }
    guard let refused else { return world }
    guard !sent[refused].isEmpty else { return nil }
    // The lock as it ends with every one but that.
    for (index, some) in sent.enumerated() where index != refused {
      for case .setUsual(let hours) in some { usual = hours }
    }
    if let usual { world.lock.change(usual) }
    for command in sent[refused] {
      world.planner.lockRefused(
        command, asked: world.at(1, 13) + Double(refused), at: world.at(1, 13, 1))
    }
    return world
  }

  @Test(arguments: [0, 1, 2]) func thePlanAndTheLockAgree(_ refused: Int) async {
    var wrong: [String] = []
    var ran = 0
    for taps in Self.three {
      guard let whole = await run(taps, refused: nil), agrees(whole) else { continue }
      guard let world = await run(taps, refused: refused) else { continue }
      ran += 1
      if !agrees(world) { wrong.append("\(taps)\n  \(story(world))") }
    }
    #expect(ran > 50)
    #expect(wrong.isEmpty, "\(wrong.count) of \(ran), such as \(wrong.first ?? "")")
  }

  /// What stayed is still in the history, and nothing of the one that was refused.
  @Test(arguments: [0, 1, 2]) func theHistoryHasTheOtherTwo(_ refused: Int) async {
    var wrong: [String] = []
    var ran = 0
    for taps in Self.three {
      guard let world = await run(taps, refused: refused),
        let whole = await run(taps, refused: nil)
      else { continue }
      ran += 1
      let at = world.at(1, 13) + Double(refused)
      let left = whole.planner.history().map(\.at).filter { $0 != at }
      if world.planner.history().map(\.at) != left { wrong.append("\(taps)") }
    }
    #expect(ran > 50)
    #expect(wrong.isEmpty, "\(wrong.count) of \(ran), such as \(wrong.first ?? "")")
  }

  /// "Undo" after that takes back the newest that stayed, or nothing, and the lock goes with it.
  @Test(arguments: [0, 1, 2]) func undoStillKeepsThemTogether(_ refused: Int) async {
    var wrong: [String] = []
    var ran = 0
    for taps in Self.three {
      guard let whole = await run(taps, refused: nil) else { continue }
      _ = await whole.planner.send(.undo, at: whole.at(1, 13, 2))
      guard agrees(whole), let world = await run(taps, refused: refused) else { continue }
      ran += 1
      let before = story(world)
      let answer = await world.planner.send(.undo, at: world.at(1, 13, 2))
      if !agrees(world) { wrong.append("\(taps)\n  \(before)\n  \(answer) \(story(world))") }
    }
    #expect(ran > 50)
    #expect(wrong.isEmpty, "\(wrong.count) of \(ran), such as \(wrong.first ?? "")")
  }
}
