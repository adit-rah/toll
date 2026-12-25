import Foundation
import Promises

@testable import PlanEngine

extension WorkedExamples {
  /// Week after week through the real plan, on nights that follow the lock as far as the case says.
  func weeks(_ example: Case) async -> String {
    let input = example.in
    let asleep = TimeOfDay(minutes: input.asleep ?? 0)
    let wake = TimeOfDay(minutes: input.wake ?? 0)
    let measured = input.data ?? true
    let world = World()
    var nights: [SleepDay] = []
    if measured {
      nights = (-28..<0).map { world.sleep($0, asleep, wake) }
      world.planner.read(nights: nights, at: world.at(0, 12))
    }
    let start = world.at(0, 13)
    _ = await world.planner.send(
      .told(
        question: PlanQuestion.keepsUp.rawValue,
        answers: (input.answers ?? []).compactMap { answerNames[$0]?.rawValue }), at: start)
    if measured {
      await world.tell(.start, "yes", at: start)
    } else {
      _ = await world.planner.send(
        .usualTimes(asleep: asleep, awake: wake, weekend: false), at: start)
    }
    guard let setupLock = world.lockTime else { return "no lock" }
    var said: [String] = []
    var done = false
    for week in 0..<(input.weeks ?? 0) {
      let moved = world.lockTime.map { $0.minutes(to: setupLock) } ?? 0
      for day in (week * 7)..<(week * 7 + 7) {
        world.record(day, held: day - week * 7 < input.stayed ?? 7)
        let onset = asleep.adding(-Int(Double(moved) * (input.follows ?? 0)))
        if measured { nights.append(world.sleep(day, onset, wake)) }
      }
      let now = world.at((week + 1) * 7, 10)
      world.planner.read(nights: nights, at: now)
      if world.planner.questions(at: now).contains(.sooner) {
        await world.tell(.sooner, "same", at: now)
      }
      var entry: String?
      if let offer = world.planner.offer(at: now) {
        let name =
          switch offer.change {
          case .earlier: "earlier"
          case .goBack: "go back"
          case .lockLater: "lock later"
          default: "other"
          }
        let yes = input.yes ?? true
        _ = await world.planner.send(.answer(offer.id, yes: yes), at: now)
        entry = "\(week + 1): \(name)\(yes ? "" : " (no)")"
      }
      if !done, world.planner.questions(at: now).contains(.keptEightWeeks) {
        done = true
        entry = "\(week + 1): plan is working"
      }
      if let entry { said.append(entry) }
    }
    let list = said.isEmpty ? "no offers" : said.joined(separator: ", ")
    return "\(list). Lock \(world.lockTime.map { PlanWords.time($0) } ?? "")"
  }
}
