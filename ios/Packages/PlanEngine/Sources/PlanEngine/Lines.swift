import Foundation
import Promises

/// A line's time set by hand. It stays put when the lock moves.
struct Own: Codable, Sendable, Equatable {
  var time: TimeOfDay
  var ends: TimeOfDay?
}

/// What one day's lines are made from.
struct LineInput {
  var lock: TimeOfDay
  var unlock: TimeOfDay
  var lockByHand = false
  /// Their usual times, where there are some.
  var asleep: TimeOfDay?
  var awake: TimeOfDay?
  var answers = Answers()
  var situation: Situation = []
  var own: [PlanLineKind: Own] = [:]
  var removed: Set<PlanLineKind> = []
  var added: Set<PlanLineKind> = []
  /// Where the usual times came from, which decides what a reason may say.
  var typed = false
  var steps = false
  /// The lock and unlock are times they chose themselves.
  var chosen = false
  /// The wake-up of an early start they said yes to. Nobody is woken after it.
  var latest: TimeOfDay?

  /// When they get up: by their sleep times, where the lock's own times were chosen apart from them.
  var wake: TimeOfDay {
    // A time they typed is theirs in any situation. A measured one stays hidden where they all do.
    let told = chosen && (typed || situation.isDisjoint(with: Lines.noSleepTimes))
    let wake = told ? awake ?? unlock : unlock
    return wake
  }

  /// When the alarm rings: the wake-up, or the earlier one they said yes to.
  var alarm: TimeOfDay { latest.map { $0.minutes(to: wake) > 0 ? $0 : wake } ?? wake }
}

enum Lines {
  /// Nothing but the lock, and nobody is told why.
  static let lockOnly: Situation = [.justTheLock, .shifts]
  static let quiet: Situation = [.newBaby, .hardTime]
  /// In these, no sentence has a sleep time in it.
  static let noSleepTimes: Situation = [
    .justTheLock, .troubleSleeping, .healthCaution, .newBaby, .shifts,
  ]

  static func sleepsInDay(_ input: LineInput) -> Bool {
    input.answers.sleepsInDay == true
  }

  /// Every line of one day, in order from waking, and those left out.
  static func day(_ input: LineInput) -> (lines: [PlanLine], leftOut: [LeftOut]) {
    var lines: [PlanLine] = []
    var out: [LeftOut] = []
    lines.append(lock(input))
    lines.append(unlock(input))
    for kind in PlanLineKind.allCases where kind != .lock && kind != .unlock {
      if input.removed.contains(kind) {
        out.append(LeftOut(kind, .theyRemovedIt))
      } else if kind != .alarm, !input.situation.intersection(lockOnly).isEmpty {
        // No situation takes out an alarm: they set it to wake up on time.
        out.append(LeftOut(kind, .justTheLock))
      } else if input.situation.contains(.ramadan), [.lastCoffee, .goOutside].contains(kind) {
        out.append(LeftOut(kind, .situation))
      } else if kind != .alarm, !input.situation.intersection(quiet).isEmpty {
        out.append(LeftOut(kind, .situation))
      } else if let why = leftOut(kind, input), !input.added.contains(kind) {
        out.append(LeftOut(kind, why))
      } else {
        var added = line(kind, input)
        // A line nobody's answers called for is there because they added it.
        if leftOut(kind, input) != nil, input.own[kind] == nil {
          added = PlanLine(kind, at: added.time, ends: added.ends, reason: .theyAddedIt)
        }
        lines.append(added)
      }
    }
    let order = PlanLineKind.allCases
    func place(_ line: PlanLine) -> (Int, Int) {
      let time =
        line.time ?? input.wake.adding(Numbers.outsideAfterWaking)
      // An alarm set a little before the unlock still belongs to the morning, ahead of it.
      let morning = line.kind == .alarm || line.kind == .goOutside
      let after = morning ? input.unlock.minutes(to: time) : input.unlock.forward(to: time)
      return (after, order.firstIndex(of: line.kind) ?? 0)
    }
    return (lines.sorted { place($0) < place($1) }, out)
  }

  /// Why a line isn't in someone's plan, or nil if it is.
  private static func leftOut(_ kind: PlanLineKind, _ input: LineInput) -> LeftOut.Why? {
    let answers = input.answers
    switch kind {
    case .alarm: return answers.alarm == true ? nil : .notAsked
    case .goOutside:
      if sleepsInDay(input) { return .answerRuledItOut }
      let wake = input.wake.minutes
      let late = wake > Numbers.dayWakeFrom && wake < Numbers.dayWakeUntil
      return late && !answers.keepsUp.contains(.notSleepyYet) ? .answerRuledItOut : nil
    case .lastCoffee: return answers.coffee == .moreAfterLunch ? nil : .notAsked
    case .freeTime: return answers.keepsUp.contains(.onlyFreeTime) ? nil : .notAsked
    case .tomorrowsTasks: return answers.keepsUp.contains(.cantStopThinking) ? nil : .notAsked
    case .reminder: return answers.keepsUp.contains(.losesTrack) ? nil : .notAsked
    case .dimLights, .lock, .unlock: return nil
    }
  }

  private static func line(_ kind: PlanLineKind, _ input: LineInput) -> PlanLine {
    if let own = input.own[kind] {
      return PlanLine(kind, at: own.time, ends: own.ends, reason: .theyChose, byHand: true)
    }
    let lock = input.lock
    func back(_ minutes: Int) -> PlanLine {
      PlanLine(kind, at: lock.adding(-minutes), reason: .beforeLock(minutes: minutes))
    }
    switch kind {
    case .alarm: return PlanLine(kind, at: input.alarm, reason: .theyChose)
    case .goOutside:
      let after = Numbers.outsideAfterWaking
      // It may still be dark, so there's no time to give.
      let dark = input.answers.outside != false && input.wake.minutes < Numbers.darkBefore
      return PlanLine(
        kind, at: dark ? nil : input.wake.adding(after), reason: .afterWaking(minutes: after))
    case .lastCoffee: return back(Numbers.coffee)
    case .freeTime:
      return PlanLine(
        kind, at: lock.adding(-Numbers.freeStarts), ends: lock.adding(-Numbers.freeEnds),
        reason: .beforeLock(minutes: Numbers.freeEnds))
    case .dimLights: return back(Numbers.dim)
    case .tomorrowsTasks: return back(Numbers.tasks)
    case .reminder: return back(Numbers.reminder)
    case .lock: return self.lock(input)
    case .unlock: return unlock(input)
    }
  }

  private static func lock(_ input: LineInput) -> PlanLine {
    PlanLine(.lock, at: input.lock, reason: lockReason(input), byHand: input.lockByHand)
  }

  /// "Before you fall asleep" is said only while it's still true, and never to someone whose sleep
  /// times stay hidden.
  private static func lockReason(_ input: LineInput) -> PlanReason {
    if input.lockByHand || input.chosen || input.situation.contains(.ramadan)
      || !input.situation.intersection(noSleepTimes).isEmpty
    {
      return .theyChose
    }
    func near(_ time: TimeOfDay) -> Bool {
      abs(input.lock.minutes(to: time)) <= Numbers.sayBeforeSleepWithin
    }
    let before = Numbers.lockBeforeSleep
    if input.answers.keepsUp.contains(.cantStopThinking), let bed = input.answers.bedTime {
      return near(bed.adding(-before)) ? .beforeBed(minutes: before) : .theyChose
    }
    guard let asleep = input.asleep else { return .theyChose }
    func said(_ minutes: Int) -> PlanReason {
      if input.typed { return .timeTheyGave }
      return input.steps ? .fromSteps : .beforeSleep(minutes: minutes)
    }
    let easy = Numbers.easyLockBeforeSleep
    if input.answers.easyStart == true, input.lock == asleep.adding(-easy) { return said(easy) }
    return near(asleep.adding(-before)) ? said(before) : .theyChose
  }

  private static func unlock(_ input: LineInput) -> PlanLine {
    var reason = PlanReason.theyChose
    if !input.chosen, input.awake == input.unlock {
      reason = input.typed ? .timeTheyGave : .usualWaking
    }
    return PlanLine(.unlock, at: input.unlock, reason: reason)
  }

  /// The lock and unlock that follow from usual times, before anyone has agreed to anything.
  static func hours(for usual: Usual.Times, answers: Answers) -> UsualHours.Hours {
    let before =
      answers.easyStart == true ? Numbers.easyLockBeforeSleep : Numbers.lockBeforeSleep
    var lock = usual.asleep.adding(-before)
    if answers.keepsUp.contains(.cantStopThinking), let bed = answers.bedTime {
      lock = bed.adding(-Numbers.lockBeforeSleep)
    }
    return UsualHours.Hours(lock: lock, unlock: usual.awake)
  }

  /// Weeknights, with Friday and Saturday later where they run later.
  static func hours(week: Usual.Times, weekend: Usual.Times?, answers: Answers) -> UsualHours {
    let weeknight = hours(for: week, answers: answers)
    guard let weekend else { return UsualHours(every: weeknight) }
    let later = Usual.weekendLater(week: week, weekend: weekend)
    return UsualHours(
      weeknights: weeknight,
      weekend: .init(
        lock: weeknight.lock.adding(later.lock), unlock: weeknight.unlock.adding(later.wake)))
  }
}
