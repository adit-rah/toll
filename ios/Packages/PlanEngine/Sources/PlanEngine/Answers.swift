import Promises

/// What someone has told the plan. A missing answer is "not known", never a guess.
struct Answers: Codable, Sendable, Equatable {
  var keepsUp: Set<KeepsUp> = []
  var troubleOften: Bool?
  /// The health check's answer: true for yes or skip.
  var health: Bool?
  /// The one sign that's kept, because the driving warning needs it.
  var sleepyByDay: Bool?
  var justTheLock: Bool?
  var under18: Bool?
  var coffee: Coffee?
  var alarm: Bool?
  var outside: Bool?
  var bedTime: TimeOfDay?
  var lieAwake: Bool?
  var sleepsInDay: Bool?
  var easyStart: Bool?
  var wantsMore: Bool?
  var enough: Bool?
  /// Two Sundays of lying awake longer or worrying more. Nothing locks earlier again.
  var awakeStops: Bool?
  var monthlyReviews: Bool?
  var saidAfternoons: Bool?

  var healthAnswer: HealthAnswer {
    health.map { $0 ? .careful : .clear } ?? .notAsked
  }

  /// The situations that follow from answers, apart from those that start and end.
  var situation: Situation {
    var out: Situation = []
    if keepsUp.contains(.troubleSleeping) || troubleOften == true { out.insert(.troubleSleeping) }
    if health == true { out.insert(.healthCaution) }
    // A health "yes" stops changes to the plan and keeps its lines, so it isn't "just the lock".
    if justTheLock == true || troubleOften == true || under18 == true {
      out.insert(.justTheLock)
    }
    return out
  }
}

extension Answers {
  init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    keepsUp = try c.decodeIfPresent(Set<KeepsUp>.self, forKey: .keepsUp) ?? []
    troubleOften = try c.decodeIfPresent(Bool.self, forKey: .troubleOften)
    health = try c.decodeIfPresent(Bool.self, forKey: .health)
    sleepyByDay = try c.decodeIfPresent(Bool.self, forKey: .sleepyByDay)
    justTheLock = try c.decodeIfPresent(Bool.self, forKey: .justTheLock)
    under18 = try c.decodeIfPresent(Bool.self, forKey: .under18)
    coffee = try c.decodeIfPresent(Coffee.self, forKey: .coffee)
    alarm = try c.decodeIfPresent(Bool.self, forKey: .alarm)
    outside = try c.decodeIfPresent(Bool.self, forKey: .outside)
    bedTime = try c.decodeIfPresent(TimeOfDay.self, forKey: .bedTime)
    lieAwake = try c.decodeIfPresent(Bool.self, forKey: .lieAwake)
    sleepsInDay = try c.decodeIfPresent(Bool.self, forKey: .sleepsInDay)
    easyStart = try c.decodeIfPresent(Bool.self, forKey: .easyStart)
    wantsMore = try c.decodeIfPresent(Bool.self, forKey: .wantsMore)
    enough = try c.decodeIfPresent(Bool.self, forKey: .enough)
    awakeStops = try c.decodeIfPresent(Bool.self, forKey: .awakeStops)
    monthlyReviews = try c.decodeIfPresent(Bool.self, forKey: .monthlyReviews)
    saidAfternoons = try c.decodeIfPresent(Bool.self, forKey: .saidAfternoons)
  }
}

/// The answers to "What keeps you up?".
public enum KeepsUp: String, Codable, Sendable, CaseIterable {
  case losesTrack, onlyFreeTime, cantStopThinking, notSleepyYet, troubleSleeping, scheduleChanges
}

public enum Coffee: String, Codable, Sendable {
  case smallAfterLunch, moreAfterLunch, morning, no
}

/// What the answers take off the table. When two disagree, the one that leaves something out wins.
public enum RuledOut: String, Sendable, CaseIterable {
  case earlierNights, sleepTimes, naps, tests, steadyMornings, weekendOffer
}

public enum AnswerRules {
  public static func ruledOut(_ keepsUp: Set<KeepsUp>, lieAwake: Bool?) -> Set<RuledOut> {
    var off: Set<RuledOut> = []
    if keepsUp.contains(.troubleSleeping) {
      off.formUnion([.earlierNights, .sleepTimes, .naps, .tests])
    }
    if keepsUp.contains(.scheduleChanges) {
      off.formUnion([.earlierNights, .steadyMornings, .weekendOffer])
    }
    // Until they've said they don't lie awake, an earlier night isn't offered.
    if keepsUp.contains(.cantStopThinking), lieAwake != false { off.insert(.earlierNights) }
    return off
  }

  public enum First: Sendable { case steadyMornings, earlierNights, nothingYet }

  /// The change that would come first for someone new.
  public static func first(
    _ keepsUp: Set<KeepsUp>, lieAwake: Bool?, sleepMinutes: Int?, weekendWakeLater: Int = 0
  ) -> First {
    let off = ruledOut(keepsUp, lieAwake: lieAwake)
    // Nobody short of sleep is asked to give up much of their weekend.
    let takesSleep =
      sleepMinutes.map { $0 < Numbers.shortSleep } == true
      && weekendWakeLater > Numbers.steadyMorningsSpread
    if keepsUp.contains(.notSleepyYet), !off.contains(.steadyMornings), !takesSleep {
      return .steadyMornings
    }
    if let sleepMinutes, sleepMinutes < Numbers.shortSleep, !off.contains(.earlierNights) {
      return .earlierNights
    }
    return .nothingYet
  }
}
