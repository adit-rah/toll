import Foundation
import Promises

/// One evening's guess, written down before its night was known, and later what happened.
public struct Scored: Codable, Sendable, Equatable {
  public let night: Night
  public let guess: Guess
  public let rival: Clock
  /// Nil until the night is in. Never changed once set.
  public internal(set) var actual: Clock?

  public init(night: Night, guess: Guess, rival: Clock, actual: Clock? = nil) {
    self.night = night
    self.guess = guess
    self.rival = rival
    self.actual = actual
  }

  /// How much later they fell asleep and woke than guessed, in minutes.
  public var miss: Clock? { actual.map { Self.apart($0, guess.asleep.middle, guess.wake.middle) } }
  public var rivalMiss: Clock? { actual.map { Self.apart($0, rival.asleep, rival.wake) } }

  private static func apart(_ actual: Clock, _ asleep: Int, _ wake: Int) -> Clock {
    Clock(asleep: actual.asleep - asleep, wake: actual.wake - wake)
  }
}

/// Every guess and how it went: what's kept.
public struct GuessBook: Codable, Sendable, Equatable {
  static let kept = 90
  public static let judged = 30

  /// Oldest first.
  public private(set) var nights: [Scored]

  public init(_ nights: [Scored] = []) { self.nights = nights }

  public init(from decoder: any Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    nights = try values.decodeIfPresent([Scored].self, forKey: .nights) ?? []
  }

  public subscript(night: Night) -> Scored? { nights.first { $0.night == night } }

  /// Writes down the guess for the evening `now` is in. Nothing when there's one already, when a
  /// record of that night is in, after midnight, or with no night to go on.
  public mutating func guess(at now: Date, from days: [SleepDay], calendar: Calendar) {
    let tonight = Night(containing: now, in: calendar)
    guard calendar.component(.hour, from: now) >= 12,
      nights.last.map({ $0.night < tonight }) ?? true,
      !Slept.all(days).values.joined().contains(where: { $0.night >= tonight })
    else { return }
    let source = Slept.before(tonight, in: days, calendar: calendar).first?.from
    let past = nights.filter { $0.guess.from == source }.compactMap(\.miss).suffix(Self.judged)
    guard
      let guess = Guess(for: tonight, from: days, calendar: calendar, past: Array(past)),
      let rival = Rival.middle(for: tonight, from: days, calendar: calendar)
    else { return }
    nights.append(Scored(night: tonight, guess: guess, rival: rival))
    nights = Array(nights.suffix(Self.kept))
  }

  /// Puts what happened beside each guess whose night is over and has a record of the same kind.
  public mutating func score(at now: Date, from days: [SleepDay], calendar: Calendar) {
    let tonight = Night(containing: now, in: calendar)
    let waiting = nights.indices.filter {
      nights[$0].actual == nil && nights[$0].night < tonight
    }
    guard !waiting.isEmpty else { return }
    let slept = Slept.all(days)
    for index in waiting {
      let entry = nights[index]
      nights[index].actual = slept[entry.guess.from]?.first { $0.night == entry.night }?.times
    }
  }

  /// Takes a night out, when someone has it forgotten.
  public mutating func drop(_ night: Night) { nights.removeAll { $0.night == night } }
}

extension GuessBook {
  /// Every night there's already a record of, guessed as if it were still to come: from the nights
  /// before it and nothing else. So the guess can be judged on the first day.
  public static func replayed(_ days: [SleepDay], until now: Date, calendar: Calendar) -> GuessBook
  {
    var book = GuessBook()
    guard let first = days.map(\.asleep).min() else { return book }
    let end = Night(containing: now, in: calendar)
    var night = max(
      Night(containing: first, in: calendar), end.adding(-kept, in: calendar))
    while night < end {
      if let evening = night.date(at: TimeOfDay(18), in: calendar) {
        let known = days.filter { $0.wake <= evening }
        book.guess(at: evening, from: known, calendar: calendar)
        if let noon = night.adding(1, in: calendar).date(at: TimeOfDay(12), in: calendar) {
          book.score(at: noon, from: days.filter { $0.wake <= noon }, calendar: calendar)
        }
      }
      night = night.adding(1, in: calendar)
    }
    return book
  }
}

/// The last 30 scored nights, the guess beside the rival.
public struct Score: Sendable, Equatable {
  public let nights: Int
  /// The middle night's miss in minutes, falling asleep and waking averaged.
  public let typicalMiss: Int
  public let rivalMiss: Int
  /// Nights each end fell inside its range.
  public let asleepInRange: Int
  public let wakeInRange: Int

  /// True once a full 30 are scored and the guess was closer than the rival.
  public var mayBeUsed: Bool { nights >= GuessBook.judged && typicalMiss < rivalMiss }

  public init(_ book: GuessBook) {
    let last = book.nights.filter { $0.actual != nil }.suffix(GuessBook.judged)
    func typical(_ misses: [Clock]) -> Int {
      misses.isEmpty
        ? 0
        : Weighted.middle(
          misses.map { (value: (abs($0.asleep) + abs($0.wake)) / 2, weight: 1) })
    }
    nights = last.count
    typicalMiss = typical(last.compactMap(\.miss))
    rivalMiss = typical(last.compactMap(\.rivalMiss))
    asleepInRange =
      last.filter { one in one.actual.map { one.guess.asleep.holds($0.asleep) } ?? false }.count
    wakeInRange =
      last.filter { one in one.actual.map { one.guess.wake.holds($0.wake) } ?? false }.count
  }
}
