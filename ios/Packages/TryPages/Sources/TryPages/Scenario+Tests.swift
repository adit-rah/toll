import Foundation
import Promises
import StandIns
import Trials

extension Scenario {
  public enum TestState: String, CaseIterable, Sendable {
    /// Never done one, and may.
    case free = "test-free"
    /// Started this evening.
    case started = "test-started"
    case on = "test-on"
    /// They ended it on the sixth day.
    case ended = "test-ended"
    /// The last night is known, and nothing is decided.
    case ready = "test-ready"
    /// Decided: they kept the coffee.
    case kept = "test-kept"

    /// How many days ago it was started.
    private var daysAgo: Int {
      switch self {
      case .free, .started: 0
      case .on, .ended: 6
      case .ready: 11
      case .kept: 12
      }
    }

    func stand(_ now: inout Snapshot) {
      let calendar = now.calendar
      let today = Around(now).today
      // Two middles a while apart, and a night that's far from both.
      let times = [TimeOfDay(23, 20), .init(0, 10), .init(23, 50), .init(0, 40), .init(23, 5)]
      let sleeps = (1...28).map {
        SleepStart(today.adding(-$0, in: calendar), times[$0 % times.count])
      }.reversed()
      now.situation = []
      now.facts[.healthAnswer] = Fact(.clear, source: .told, asOf: now.now)
      now.facts[.recentSleepStarts] = Fact(
        Array(sleeps.suffix(14)), source: .measured(nights: 14), asOf: now.now)
      var trials = Trials()
      defer { now.own.trials = trials }
      guard self != .free else { return }
      var around = Around(now)
      var dice = Dice(seed: 5)
      let pair = Pair(
        Change(.lateCoffee, at: .init(14, 50)), Change(.brightLights, at: .init(22, 0)))
      for ago in (0...daysAgo).reversed() {
        let day = today.adding(-ago, in: calendar)
        around.now = ago == 0 ? now.now : day.date(at: .init(13, 0), in: calendar) ?? now.now
        around.sleeps = sleeps.filter { $0.night < day }.suffix(14)
        if ago == daysAgo { trials.carryOut(.start(pair), around, using: &dice) }
        trials.look(at: around)
      }
      if self == .ended { trials.carryOut(.end, around, using: &dice) }
      if self == .kept { trials.carryOut(.keep([.lateCoffee]), around, using: &dice) }
    }
  }
}
