import Promises

/// What a test can be about. None of them moves anyone's bedtime or wake-up.
public enum Habit: String, Codable, Sendable, CaseIterable {
  case lateCoffee, brightLights, phoneInBed
  case reading, lateExercise, alcohol, coolRoom

  /// The first list, and what's behind "Something else".
  public static let first: [Habit] = [.lateCoffee, .brightLights, .phoneInBed]
  public static let more: [Habit] = [.reading, .lateExercise, .alcohol, .coolRoom]

  /// The plan's own line for it, which shows on the home screen once it's kept.
  public var line: PlanLineKind? {
    switch self {
    case .lateCoffee: .lastCoffee
    case .brightLights: .dimLights
    default: nil
    }
  }

  /// The time it goes by, for someone whose apps lock at this time. Nil for one that has none.
  public func time(lock: TimeOfDay?, coffee: TimeOfDay? = nil) -> TimeOfDay? {
    let lock = lock ?? Numbers.lock
    func before(_ minutes: Int) -> TimeOfDay {
      lock.adding(-minutes).rounded(to: Numbers.rounding)
    }
    return switch self {
    case .lateCoffee: coffee ?? before(Numbers.coffee)
    case .brightLights: before(Numbers.lights)
    case .lateExercise: before(Numbers.exercise)
    case .phoneInBed, .reading, .alcohol, .coolRoom: nil
    }
  }
}

/// A habit with the time it had when the test started. The time stays put if the lock moves.
public struct Change: Codable, Sendable, Hashable {
  public let habit: Habit
  public let time: TimeOfDay?

  public init(_ habit: Habit, at time: TimeOfDay? = nil) {
    self.habit = habit
    self.time = time
  }
}

/// What's compared: the habit they chose, and the app's own or ordinary days.
public struct Pair: Codable, Sendable, Hashable {
  public let first: Change
  /// Nil for ordinary days.
  public let second: Change?

  public init(_ first: Change, _ second: Change?) {
    self.first = first
    self.second = second?.habit == first.habit ? nil : second
  }

  public var changes: [Change] { [first] + (second.map { [$0] } ?? []) }
}

/// What the app would pick, from what they've told it and nothing else. It never picks alcohol or
/// exercise by itself.
public struct Picking: Sendable {
  public var lock: TimeOfDay?
  /// The plan's last coffee, where it has that line.
  public var coffee: TimeOfDay?
  public var drinksCoffeeLate: Bool
  /// Already tried, so another comes first.
  public var tried: Set<Habit>

  public init(
    lock: TimeOfDay?, coffee: TimeOfDay? = nil, drinksCoffeeLate: Bool = false,
    tried: Set<Habit> = []
  ) {
    self.lock = lock
    self.coffee = coffee
    self.drinksCoffeeLate = drinksCoffeeLate
    self.tried = tried
  }

  private func change(_ habit: Habit) -> Change {
    Change(habit, at: habit.time(lock: lock, coffee: coffee))
  }

  /// Nil is "I don't know": then both are the app's.
  public func pair(with theirs: Habit?) -> Pair {
    let known: [Habit] = (drinksCoffeeLate ? [.lateCoffee] : []) + [.brightLights]
    if let theirs {
      let mine = known.first { $0 != theirs && !tried.contains($0) }
      return Pair(change(theirs), mine.map(change))
    }
    let fresh = known.filter { !tried.contains($0) }
    let picks = fresh.isEmpty ? known : fresh
    return Pair(change(picks[0]), picks.dropFirst().first.map(change))
  }
}
