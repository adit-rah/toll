import Promises

/// What may be compared over past nights. The list is closed: each is something the person did in
/// this app or agreed to.
public enum Thing: Sendable, CaseIterable {
  /// The lock left on all night, against unlocked early.
  case lockKept
  /// The weeks after they agreed to an earlier lock, against the weeks before.
  case earlierLock
  /// A lock at about the usual time, against one more than 45 minutes later.
  case usualTime
}

enum Outcome: CaseIterable {
  case minutesAsleep
  /// When they fell asleep.
  case asleepAt
}

/// The one gate for both answers here.
public enum Quiet {
  /// While this holds, nothing is compared and no test has an answer.
  public static func holds(_ situation: Situation) -> Bool {
    !situation.isDisjoint(with: .noSleepTimes)
  }
}

public enum Ranking {
  /// A difference smaller than this either way doesn't matter to anyone.
  static let matters = 15.0
  private static let later = 45
  private static let about = 45

  /// What would be most worth testing, the best first. It's for choosing what to offer and is never
  /// shown: two things going together on past nights says nothing about what either does.
  public static func worthTesting(
    _ nights: [HelpNight], situation: Situation, using dice: inout Dice
  ) -> [Thing] {
    guard !Quiet.holds(situation) else { return [] }
    let locked = nights.compactMap(\.lockedAt).sorted()
    let usual = locked.isEmpty ? nil : locked[locked.count / 2]
    var found: [(thing: Thing, chance: Double)] = []
    for thing in Thing.allCases {
      let split = nights.compactMap { night in side(thing, night, usual).map { (night, $0) } }
      guard
        let compared = Compared.of(split.map(\.0), with: split.map(\.1), using: &dice),
        // Nothing to learn where every range is already inside what matters.
        let chance = compared.values.filter({ abs($0.difference) + $0.spread > matters })
          .map(\.p).min()
      else { continue }
      found.append((thing, chance))
    }
    return found.sorted { $0.chance < $1.chance }.map(\.thing)
  }

  private static func side(_ thing: Thing, _ night: HelpNight, _ usual: Int?) -> Bool? {
    switch thing {
    case .lockKept: return night.unlockedEarly.map { !$0 }
    case .earlierLock: return night.afterEarlierLock
    case .usualTime:
      guard let at = night.lockedAt, let usual else { return nil }
      if at - usual > later { return false }
      return abs(at - usual) <= about ? true : nil
    }
  }
}
