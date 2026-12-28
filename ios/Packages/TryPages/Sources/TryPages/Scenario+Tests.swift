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
    /// Past the first look, with nights that vary too much to say.
    case notClear = "test-not-clear"
    case helped = "test-helped"
    case noDifference = "test-no-difference"
    /// Ran all its days.
    case noAnswer = "test-no-answer"
    case paused = "test-paused"
    /// Decided: they kept the coffee.
    case kept = "test-kept"

    /// How many days ago it was started.
    private var daysAgo: Int {
      switch self {
      case .free, .started: 0
      case .on, .ended, .paused: 6
      case .ready, .helped, .noDifference: 21
      case .notClear: 24
      case .noAnswer: 92
      case .kept: 23
      }
    }

    func stand(_ now: inout Snapshot) {
      let calendar = now.calendar
      let today = Around(now).today
      // How far nights stray, and how much sooner they come with the change.
      let spread =
        switch self {
        case .notClear: 60
        case .noAnswer: 120
        default: 5
        }
      let sooner = self == .noDifference ? 0 : 35
      let swing = [0, 2, -2, 1, -1, 2, -2, 1, -1]
      var trials = Trials()
      func night(_ ago: Int) -> SleepStart {
        let day = today.adding(-ago, in: calendar)
        let changed = trials.all.last?.side(on: day, in: calendar) == .first
        let off = swing[ago % 9] * spread
        return SleepStart(day, TimeOfDay(23, 45).adding(off - (changed ? sooner : 0)))
      }
      let sleeps = (1...14).reversed().map(night)
      now.situation = []
      now.facts[.healthAnswer] = Fact(.clear, source: .told, asOf: now.now)
      now.facts[.recentSleepStarts] = Fact(
        sleeps, source: .measured(nights: 14), asOf: now.now)
      defer { now.own.trials = trials }
      guard self != .free else { return }
      var around = Around(now)
      var dice = Dice(seed: 5)
      let change = Change(.lateCoffee, at: .init(14, 50))
      for ago in (0...daysAgo).reversed() {
        let day = today.adding(-ago, in: calendar)
        around.now = ago == 0 ? now.now : day.date(at: .init(13, 0), in: calendar) ?? now.now
        around.sleeps = (ago + 1...ago + 14).reversed().map(night)
        if ago == daysAgo { trials.carryOut(.startUntilClear(change), around, using: &dice) }
        trials.look(at: around)
      }
      if self == .paused { now.situation = [.ill] }
      if self == .ended { trials.carryOut(.end, around, using: &dice) }
      if self == .kept { trials.carryOut(.keep([.lateCoffee]), around, using: &dice) }
    }
  }
}
