import Foundation

extension HomeSnapshot.Bar {
  /// How a night reads as a dot (D65, D138): filled when the lock ran; hollow with its reason's mark
  /// when it didn't. A night that was due and didn't lock has a mark of its own, as a night away
  /// does, so it reads apart from a night the lock ran without Health's sleep, which stays filled
  /// with Health's mark. Neither is a dash or "missed"; both count as This week counts them (#44,
  /// D54).
  public enum Dot: Equatable, Sendable {
    case ran
    /// The lock ran, and Apple Health has no sleep for the night: not recorded, or no sleep.
    case ranWithoutSleep
    case hollow(Mark)
    /// No night: before setup, or none scheduled.
    case noNight
    case ahead
  }

  public enum Mark: Equatable, Sendable {
    case notLocked, away, off, noScreenTime
  }

  public var dot: Dot {
    switch night {
    case .stopped: noSleep ? .ranWithoutSleep : .ran
    case .missed: .hollow(.notLocked)
    case .away: .hollow(.away)
    case .off: .hollow(.off)
    case .noScreenTime: .hollow(.noScreenTime)
    case .noBlock: .noNight
    case .ahead: .ahead
    }
  }

  /// The two marks a row of dots explains in words under it (D138): the others name themselves.
  public enum Key: Hashable, Sendable, CaseIterable {
    case notLocked, noSleep

    public var text: String {
      switch self {
      case .notLocked: Copy.YourSleep.keyNotLocked
      case .noSleep: Copy.YourSleep.keyNoSleep
      }
    }
  }
}

extension [HomeSnapshot.Bar] {
  /// Nights the lock ran that Apple Health has no sleep for (D138), for someone who chose Health
  /// and whose Health has sleep on another of these nights. With none on any of them, nothing is
  /// marked: Your sleep's measures already say Health has none, and every dot marked would only
  /// repeat it. Health's sleep comes as a correction on a later opening, so a night marked this
  /// morning loses its mark once a watch's sleep arrives.
  func markingSleep(_ past: [PastNight], health: Bool) -> [HomeSnapshot.Bar] {
    guard health else { return self }
    let slept = Set(past.filter { $0.slept != nil }.map(\.night))
    let ran = filter { if case .stopped = $0.night { true } else { false } }
    guard ran.contains(where: { $0.key.map(slept.contains) == true }) else { return self }
    return map { bar in
      var bar = bar
      if case .stopped = bar.night, let key = bar.key { bar.noSleep = !slept.contains(key) }
      return bar
    }
  }

  /// The marks under a row that need words, in a fixed order, each once.
  public var keys: [HomeSnapshot.Bar.Key] {
    HomeSnapshot.Bar.Key.allCases.filter { key in
      contains { bar in
        switch key {
        case .notLocked: bar.night == .missed
        case .noSleep: bar.dot == .ranWithoutSleep
        }
      }
    }
  }
}
