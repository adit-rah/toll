import Foundation
import Promises

extension State {
  /// A week too full to suggest anything in.
  struct Busy: Codable, Sendable, Equatable {
    /// The Monday things go on again.
    var until: Night
    /// They said not to wait.
    var off = false
    /// How many days of the week were long. Nil in a file from before it was kept.
    var days: Int?
  }
}

extension Planner {
  /// Nothing new is suggested until the morning of the last day, when it ends by itself.
  func comingUp(_ first: Night, _ last: Night, at now: Date) -> PlanAnswer {
    read(at: now) {
      guard first > $0.night, last >= first else { return .notApplied(.tooLate) }
      guard Clock.nights(from: first, to: last) < Numbers.bigMostDays else {
        return .notApplied(.tooLong)
      }
      $0.endHeld(.somethingBig)
      $0.state.big = ComingUp(first: first, last: last)
      $0.state.situations.append(
        .init(raw: Situation.somethingBig.rawValue, from: $0.night, to: last))
      return .done
    }
  }

  /// One stretch a day, from its first start to its last end.
  func calendarWeek(_ days: [DateInterval], at now: Date) -> PlanAnswer {
    read(at: now) {
      // By the date, not the night: before noon on Monday, "Monday" is a week away.
      let noon = $0.calendar.startOfDay(for: now).addingTimeInterval(12 * 3600)
      let today = Night(containing: noon, in: $0.calendar)
      let toMonday = (8 - today.weekday(in: $0.calendar)) % 7 + 1
      let monday = today.adding(toMonday, in: $0.calendar)
      let long = days.count { $0.duration > Numbers.longDay }
      if long >= Numbers.longDaysInAFullWeek {
        if $0.state.busy?.until != monday { $0.state.busy = .init(until: monday) }
        $0.state.busy?.days = long
      } else if $0.state.busy?.off == false {
        $0.state.busy = nil
      }
      return .done
    }
  }

  func dontWait(at now: Date) -> PlanAnswer {
    read(at: now) {
      $0.state.busy?.off = true
      return .done
    }
  }
}

extension Moment {
  var waitsForMonday: Bool {
    state.busy.map { !$0.off && night < $0.until } ?? false
  }

  /// Ends what holds for some nights only, whether or not it has begun.
  /// The week after something ends, whether they ended it or its day passed.
  var restsAfterSituation: Bool {
    state.situations.contains { held in
      guard let to = held.to, to <= night,
        !Situation(rawValue: held.raw).isDisjoint(with: Offers.silencing)
      else { return false }
      return Clock.nights(from: to, to: night) < Numbers.afterSituation
    }
  }

  mutating func endHeld(_ situation: Situation) {
    let night = night
    let raw = situation.rawValue
    let running = { (held: State.Held) in
      held.raw == raw && held.to.map { $0 > night } != false
    }
    let begun = state.situations.contains { running($0) && $0.from < night }
    state.situations.removeAll { running($0) && $0.from >= night }
    for index in state.situations.indices where running(state.situations[index]) {
      state.situations[index].to = night
    }
    // The old plan comes back, and nothing is suggested for a week.
    if begun { state.waits.quiet(until: night.adding(Numbers.afterSituation, in: calendar)) }
  }

  /// The night before the big day, the evening's writing comes earlier.
  func isBeforeTheBigDay(_ evening: Night) -> Bool {
    state.big.map { evening.adding(1, in: calendar) == $0.first } ?? false
  }

  private var comingUpTimes: ComingUpTimes? {
    guard let plan = plan() else { return nil }
    func time(_ kind: PlanLineKind, _ lines: [PlanLine], moved minutes: Int) -> TimeOfDay? {
      lines.first { $0.kind == kind }?.time?.adding(minutes)
    }
    let weekend = plan.weekend ?? plan.lines
    let earlier = -Numbers.bigTasksEarlier
    let after = Numbers.secondAlarmAfter
    return ComingUpTimes(
      tasks: time(.tomorrowsTasks, plan.lines, moved: earlier),
      weekendTasks: time(.tomorrowsTasks, weekend, moved: earlier),
      secondAlarm: time(.alarm, plan.lines, moved: after),
      weekendSecondAlarm: time(.alarm, weekend, moved: after))
  }

  func differentFacts(_ facts: inout Facts) {
    facts[.comingUpTimes] = comingUpTimes.map { Fact($0, source: .told, asOf: now) }
    facts[.zoneChanged] = state.zoneChanged.flatMap {
      Offers.recent($0, within: Numbers.settling, of: night)
        ? Fact($0, source: .told, asOf: now) : nil
    }
    if waitsForMonday, let until = state.busy?.until {
      facts[.fullWeek] = Fact(until, source: .told, asOf: now)
      facts[.fullWeekDays] = state.busy?.days.map { Fact($0, source: .told, asOf: now) }
    }
    if let big = state.big, situation.contains(.somethingBig) {
      facts[.comingUp] = Fact(big, source: .told, asOf: now)
      // The evening before the day: the morning after it gets the second alarm.
      facts[.bigDay] = Fact(big.first.adding(-1, in: calendar), source: .told, asOf: now)
      if isBeforeTheBigDay(night),
        let alarm = tonight(night, span: nil)?.lines.first(where: { $0.line.kind == .alarm })
      {
        let again = alarm.at.addingTimeInterval(Double(Numbers.secondAlarmAfter * 60))
        facts[.secondAlarm] = Fact(again, source: .told, asOf: now)
      }
    }
    if state.answers.outside == false {
      facts[FactKey<Bool>("plan.opensCurtains")] = Fact(true, source: .told, asOf: now)
    }
    facts[.shifts] = state.working.map { Fact($0.shifts, source: .told, asOf: now) }
    if let fasting = state.ramadan {
      facts[.ramadan] = Fact(fasting.times, source: .told, asOf: now)
    }
  }
}
