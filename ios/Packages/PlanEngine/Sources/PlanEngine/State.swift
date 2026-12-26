import Foundation
import Promises

/// Everything plan.json holds. A missing key takes its default, so an older file still reads.
struct State: Codable, Sendable, Equatable {
  static let current = 1
  var schema = State.current

  var answers = Answers()
  var typed: Typed?
  /// Lock times someone chose, as they chose them.
  var lockTimes: UsualHours?
  /// The morning of an early start they said yes to. It holds whatever happens to the lock after.
  var earlyWake: EarlyWake?
  var days: [SleepDay] = []
  var situations: [Held] = []
  var own: [String: Own] = [:]
  var removed: Set<PlanLineKind> = []
  var added: Set<PlanLineKind> = []
  var history: [PlanEvent] = []

  /// The night the lock was first agreed.
  var started: Night?
  /// The clock of the place they're in, and when it last changed.
  var zone: String?
  var zoneChanged: Night?

  var moves = Moves()
  var waits = Waits()

  var event: CalendarTimes?
  var tonight: OneNight?
  var clocks: ClockSteps?
  var testRunning = false
  /// Something big they told it about, a full week, Ramadan, and their shifts.
  var big: ComingUp?
  var busy: Busy?
  /// The days a test leaves one of the plan's lines out, by the line. Nil with no test on, so a plan
  /// that never had one is saved as it always was.
  var testHides: [String: [Night]]?
  /// The days a test gives one of them a time of its own.
  var testTimes: [String: [TestTime]]?
  var ramadan: Fasting?
  var working: Working?
  /// The night the plan last sent the lock an earlier time.
  var sentEarlier: Night?
  /// Nights before this one have been forgotten.
  var since: Night?
  var long: LongLook?
  /// The night whose sleep, and any before it, is no longer spoken of.
  var forgotLast: Night?
  /// When they last deleted their nights. Sleep that had begun by then is never taken in again,
  /// however often Apple Health offers it. A night alone can't say that: in the morning it is still
  /// the night just slept.
  var forgotAt: Date?
  /// What the file held and couldn't be read (`Unsure`). Kept, so it doesn't look like "not asked" once
  /// the file is written again.
  var unsure: Set<Unsure> = []

  struct Typed: Codable, Sendable, Equatable {
    var week: Usual.Times
    var weekend: Usual.Times?
  }

  struct EarlyWake: Codable, Sendable, Equatable {
    var night: Night
    var time: TimeOfDay
    var agreed: Date
  }

  /// A situation from one night until another. No end is still going.
  struct Held: Codable, Sendable, Equatable {
    var raw: Int
    var from: Night
    var to: Night?
  }

  /// How far the night has moved, and what the checks on it have found.
  struct Moves: Codable, Sendable, Equatable {
    /// Minutes the plan's offers have moved the lock earlier. Never past the most.
    var earlier = 0
    /// Steps since the baseline below.
    var steps = 0
    /// Where the lock was and when they fell asleep, before the first step.
    var baseAsleep: TimeOfDay?
    var baseLock: TimeOfDay?
    /// When they fell asleep at the time the lock was set from.
    var reference: TimeOfDay?
    /// Where the lock was before the plan's first step, which "go back" returns to.
    var backTo: TimeOfDay?
    var holdUntil: Night?
    /// Their answer to "Do you fall asleep sooner now?", for the number of steps it was about.
    var sooner: Sooner?
    var wentBack = false
    /// Said once, so a review asked twice gives one answer.
    var verdict: Verdict?
    /// "That's as far as it goes" has had its answer.
    var saidAsFar = false

    struct Sooner: Codable, Sendable, Equatable {
      var steps: Int
      var answer: String
    }

    struct Verdict: Codable, Sendable, Equatable {
      var review: Night
      var failed: Bool
      var holding: Bool
    }
  }

  struct Waits: Codable, Sendable, Equatable {
    /// Nothing lasting is offered before this night.
    var quietUntil: Night?
    /// A "keep" holds back the same question, by its kind.
    var kept: [String: Night] = [:]
    var lockByHand: Night?
    var wakeByHand: Night?
    var handLock: TimeOfDay?
    var lastChange: Night?
    /// The review whose offer has had its answer.
    var answered: Night?
    var askedWeekend = false
    var steadyMornings = false
    /// A "no" to a question about one night, or one clock change, by what was asked.
    var declined: [String: Night] = [:]
    /// The lock a late event would have had, when they said no, and how often tonight.
    var lateNo: LateNo?
    var helping: Night?
    /// The last two weeks' answers about lying awake and worry, oldest first.
    var awake: [Awake]?
    /// The last Sunday whose review was looked through.
    var reviewed: Night?
    var unlockedAsked: Night?
  }

  struct Awake: Codable, Sendable, Equatable {
    var review: Night
    var yes: Bool
  }

  struct LateNo: Codable, Sendable, Equatable {
    var night: Night
    var lock: Date
    var times: Int
  }

  struct CalendarTimes: Codable, Sendable, Equatable {
    var night: Night
    /// Tonight's last end and tomorrow's first start. Never a title.
    var lastEnd: Date?
    var firstStart: Date?
  }

  struct OneNight: Codable, Sendable, Equatable {
    var night: Night
    var change: PlanChange
  }

  struct ClockSteps: Codable, Sendable, Equatable {
    /// The Saturday night the clocks change in, and how much they jump.
    var night: Night
    var minutes: Int
  }
}

extension State {
  init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    func get<T: Decodable>(_ key: CodingKeys, _ fallback: T) throws -> T {
      try c.decodeIfPresent(T.self, forKey: key) ?? fallback
    }
    schema = try get(.schema, State.current)
    answers = try get(.answers, Answers())
    typed = try c.decodeIfPresent(Typed.self, forKey: .typed)
    lockTimes = try c.decodeIfPresent(UsualHours.self, forKey: .lockTimes)
    earlyWake = try c.decodeIfPresent(EarlyWake.self, forKey: .earlyWake)
    days = try get(.days, [])
    situations = try get(.situations, [])
    own = try get(.own, [:])
    removed = try get(.removed, [])
    added = try get(.added, [])
    history = try get(.history, [])
    started = try c.decodeIfPresent(Night.self, forKey: .started)
    zone = try c.decodeIfPresent(String.self, forKey: .zone)
    zoneChanged = try c.decodeIfPresent(Night.self, forKey: .zoneChanged)
    moves = try get(.moves, Moves())
    waits = try get(.waits, Waits())
    event = try c.decodeIfPresent(CalendarTimes.self, forKey: .event)
    tonight = try c.decodeIfPresent(OneNight.self, forKey: .tonight)
    clocks = try c.decodeIfPresent(ClockSteps.self, forKey: .clocks)
    testRunning = try get(.testRunning, false)
    big = try c.decodeIfPresent(ComingUp.self, forKey: .big)
    busy = try c.decodeIfPresent(Busy.self, forKey: .busy)
    testHides = try c.decodeIfPresent([String: [Night]].self, forKey: .testHides)
    testTimes = try c.decodeIfPresent([String: [TestTime]].self, forKey: .testTimes)
    ramadan = try c.decodeIfPresent(Fasting.self, forKey: .ramadan)
    working = try c.decodeIfPresent(Working.self, forKey: .working)
    sentEarlier = try c.decodeIfPresent(Night.self, forKey: .sentEarlier)
    since = try c.decodeIfPresent(Night.self, forKey: .since)
    long = try c.decodeIfPresent(LongLook.self, forKey: .long)
    forgotLast = try c.decodeIfPresent(Night.self, forKey: .forgotLast)
    forgotAt = try c.decodeIfPresent(Date.self, forKey: .forgotAt)
    unsure = try get(.unsure, [])
  }

  /// The situations holding on a night.
  func situation(on night: Night) -> Situation {
    situations.reduce(into: answers.situation) { out, held in
      if held.from <= night, held.to.map({ night < $0 }) ?? true {
        out.formUnion(Situation(rawValue: held.raw))
      }
    }
  }

  /// The nights between two on which a situation held.
  func nights(with wanted: Situation, from: Night, to: Night, _ calendar: Calendar) -> [Night] {
    let held = situations.filter { Situation(rawValue: $0.raw).contains(wanted) }
    guard !held.isEmpty else { return [] }
    return (0..<max(0, Clock.nights(from: from, to: to))).map { from.adding($0, in: calendar) }
      .filter { night in held.contains { $0.from <= night && ($0.to.map { night < $0 } ?? true) } }
  }

  /// The nights either side stay as they were.
  mutating func wasNotIll(on night: Night, in calendar: Calendar) {
    situations = situations.flatMap { held -> [Held] in
      guard Situation(rawValue: held.raw).contains(.ill), held.from <= night,
        held.to.map({ night < $0 }) ?? true
      else { return [held] }
      let next = night.adding(1, in: calendar)
      var left: [Held] = []
      if held.from < night { left.append(.init(raw: held.raw, from: held.from, to: night)) }
      if held.to.map({ next < $0 }) ?? true {
        left.append(.init(raw: held.raw, from: next, to: held.to))
      }
      return left
    }
  }

  /// Weeks that aren't counted in any result.
  func isOdd(_ night: Night) -> Bool {
    situations.contains { $0.from <= night && ($0.to.map { night < $0 } ?? true) }
  }

  var ownLines: [PlanLineKind: Own] {
    var out: [PlanLineKind: Own] = [:]
    for (key, value) in own {
      if let kind = PlanLineKind(rawValue: key) { out[kind] = value }
    }
    return out
  }
}

extension State.Moves {
  init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    earlier = try c.decodeIfPresent(Int.self, forKey: .earlier) ?? 0
    steps = try c.decodeIfPresent(Int.self, forKey: .steps) ?? 0
    baseAsleep = try c.decodeIfPresent(TimeOfDay.self, forKey: .baseAsleep)
    baseLock = try c.decodeIfPresent(TimeOfDay.self, forKey: .baseLock)
    reference = try c.decodeIfPresent(TimeOfDay.self, forKey: .reference)
    backTo = try c.decodeIfPresent(TimeOfDay.self, forKey: .backTo)
    holdUntil = try c.decodeIfPresent(Night.self, forKey: .holdUntil)
    sooner = try c.decodeIfPresent(Sooner.self, forKey: .sooner)
    wentBack = try c.decodeIfPresent(Bool.self, forKey: .wentBack) ?? false
    verdict = try c.decodeIfPresent(Verdict.self, forKey: .verdict)
    saidAsFar = try c.decodeIfPresent(Bool.self, forKey: .saidAsFar) ?? false
  }
}

extension State.Waits {
  init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    quietUntil = try c.decodeIfPresent(Night.self, forKey: .quietUntil)
    kept = try c.decodeIfPresent([String: Night].self, forKey: .kept) ?? [:]
    lockByHand = try c.decodeIfPresent(Night.self, forKey: .lockByHand)
    wakeByHand = try c.decodeIfPresent(Night.self, forKey: .wakeByHand)
    handLock = try c.decodeIfPresent(TimeOfDay.self, forKey: .handLock)
    lastChange = try c.decodeIfPresent(Night.self, forKey: .lastChange)
    answered = try c.decodeIfPresent(Night.self, forKey: .answered)
    askedWeekend = try c.decodeIfPresent(Bool.self, forKey: .askedWeekend) ?? false
    steadyMornings = try c.decodeIfPresent(Bool.self, forKey: .steadyMornings) ?? false
    lateNo = try c.decodeIfPresent(State.LateNo.self, forKey: .lateNo)
    declined = try c.decodeIfPresent([String: Night].self, forKey: .declined) ?? [:]
    helping = try c.decodeIfPresent(Night.self, forKey: .helping)
    awake = try c.decodeIfPresent([State.Awake].self, forKey: .awake)
    reviewed = try c.decodeIfPresent(Night.self, forKey: .reviewed)
    unlockedAsked = try c.decodeIfPresent(Night.self, forKey: .unlockedAsked)
  }
}

extension State.Waits {
  /// A wait already asked for is never cut short by a shorter one.
  mutating func quiet(until night: Night) {
    quietUntil = quietUntil.map { max($0, night) } ?? night
  }
}
