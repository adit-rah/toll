import Promises
import Words

extension SetupWords {
  var yourPlan: Phrase { "Here’s your plan.".phrase }
  var changeLater: Phrase { "You can change any of this later.".phrase }
  var nothingLocks: Phrase { "Nothing locks yet".phrase }
  var noApps: Phrase { "You haven’t chosen any apps.".phrase }
  var chooseAgain: Phrase { "Choose your apps again.".phrase }
  var timesRefused: Phrase { "iPhone didn’t take the lock times.".phrase }
  var cannotRead: Phrase { "Your lock settings can’t be read.".phrase }
  var canStillUnlock: Phrase { "You can still unlock them at night.".phrase }
  /// Where the two times come from.
  func fromSleep(_ minutes: Int) -> Phrase {
    "From \(Format.minutes(minutes)) before you sleep until you wake up.".phrase
  }
  func fromBed(_ minutes: Int) -> Phrase {
    "From \(Format.minutes(minutes)) before you get into bed until you wake up.".phrase
  }
  var yourDay: Phrase { "Your day".phrase }
  var startTonight: Phrase { "Start tonight".phrase }
  var start: Phrase { "Start".phrase }
  var startWithoutLocking: Phrase { "Start without locking".phrase }

  // For whoever has a lock already.
  func keepApps(_ apps: Int) -> Phrase {
    (apps == 1 ? "Keep the one you chose" : "Keep the \(apps) you chose").phrase
  }
  var chooseOthers: Phrase { "Choose again".phrase }
  var appsYouChoose: Phrase { "The apps you choose".phrase }
  var listAfterStart: Phrase { "You choose them after you tap Start.".phrase }
  var nothingChangesYet: Phrase { "Your lock stays as it is until you tap Start.".phrase }
  var lockDidNotChange: Phrase { "Your lock didn’t change.".phrase }
  var keptSomeTimes: Phrase { "Your lock kept some of its old times.".phrase }
  var newTimesWait: Phrase { "Your new times start when apps unlock.".phrase }
  var saved: Phrase { "That’s saved.".phrase }
  /// "tomorrow at 11:10 pm", or only the time today.
  func appsLock(_ moment: String) -> Phrase {
    (moment.contains(" at ") ? "Apps lock \(moment)." : "Apps lock at \(moment).").phrase
  }

  func range(_ times: LockTimes.Pair) -> Phrase { Format.range(times.lock, times.unlock).phrase }

  func name(of line: PlanLineKind) -> Phrase {
    switch line {
    case .alarm, .unlock: shared.wakeUp
    case .goOutside: shared.goOutside
    case .lastCoffee: shared.lastCoffee
    case .freeTime: shared.freeTime
    case .dimLights: shared.dimTheLights
    case .tomorrowsTasks: shared.writeTomorrowsTasks
    case .reminder: lastReminder
    case .lock: lock
    }
  }

  var lastReminder: Phrase { "Last reminder".phrase }
  var openTheCurtains: Phrase { "Open the curtains".phrase }

  /// Why a line is in the plan: what they ticked, or what it's counted from. `hasLock` when one comes, so that a line can
  /// say how long before it. `asleep` is nil for whoever leaves their sleep alone.
  func why(
    _ line: PlanLine, hasLock: Bool = true, asleep: TimeOfDay? = nil,
    because ticked: Set<KeptUpBy> = []
  ) -> Phrase? {
    if line.kind == .alarm, line.time != nil { return youTurnedItOn }
    if line.byHand || line.reason == .theyChose { return nil }
    if let answer = answer(line.kind), ticked.contains(answer) { return because(answer) }
    switch (line.kind, line.reason) {
    case (.goOutside, _): return "Soon after you wake up".phrase
    case (.freeTime, _): return line.ends.map(yoursUntil)
    case (.lastCoffee, _)
    where line.time.map { time in asleep.map { isAboutNine(time.minutes(to: $0)) } ?? false }
      ?? false:
      return nineHoursBeforeSleep
    case (_, .beforeLock(let minutes)): return hasLock ? beforeTheLock(minutes) : nil
    default: return nil
    }
  }

  private func answer(_ line: PlanLineKind) -> KeptUpBy? {
    switch line {
    case .reminder: .losesTrack
    case .freeTime: .onlyFreeTime
    case .tomorrowsTasks: .cantStopThinking
    default: nil
    }
  }

  func because(_ answer: KeptUpBy) -> Phrase? {
    switch answer {
    case .losesTrack: "Because you lose track of time".phrase
    case .onlyFreeTime: "Because it’s your only free time".phrase
    case .cantStopThinking: "Because you can’t stop thinking".phrase
    case .notSleepyYet, .troubleSleeping, .scheduleChanges: nil
    }
  }
  /// The alarm, which nobody has without asking for it.
  var youTurnedItOn: Phrase { "You turned it on".phrase }

  /// Within half an hour of nine, so the words are true.
  private func isAboutNine(_ minutes: Int) -> Bool {
    abs((minutes + 1440) % 1440 - 540) <= 30
  }

  var nineHoursBeforeSleep: Phrase { "About 9 hours before sleep".phrase }

  func yoursUntil(_ time: TimeOfDay) -> Phrase { "Yours until \(Format.time(time))".phrase }

  func beforeTheLock(_ minutes: Int) -> Phrase {
    guard minutes < 60 else {
      let length = Format.length(minutes: minutes)
      return Phrase(
        "\(length.text) before the lock", spoken: length.spoken.map { "\($0) before the lock" })
    }
    return Phrase(
      "\(minutes)\u{a0}min before the lock", spoken: "\(Format.minutes(minutes)) before the lock")
  }

  // After the lock time.
  var nowOrTomorrow: Phrase { "Lock now, or start tomorrow?".phrase }
  var usualLockTimes: Phrase { "Your usual lock times".phrase }
  /// `usual` when none comes tonight.
  func pastLock(_ lock: TimeOfDay, usual: Bool = false) -> Phrase {
    "It’s past \(Format.time(lock)), your \(usual ? "usual " : "")lock time.".phrase
  }
  func lockNow(until unlock: TimeOfDay) -> Phrase {
    "Lock now until \(Format.time(unlock))".phrase
  }
  /// "tomorrow at 11:10 pm", or only the time once midnight has passed.
  func start(_ moment: String) -> Phrase {
    (moment.contains(" at ") ? "Start \(moment)" : "Start at \(moment)").phrase
  }

  var planLines: [Line] {
    let times = Self.someTimes
    return [
      yourPlan, nowOrTomorrow, lockDidNotChange, keptSomeTimes, saved, appsLock("11:10\u{a0}pm"),
      appsLock("tomorrow at 11:10\u{a0}pm"),
    ].map { Line($0, .headline) }
      + times.flatMap { [pastLock($0), pastLock($0, usual: true)] }.map { Line($0, .headline) }
      + [
        changeLater, noApps, chooseAgain, timesRefused, cannotRead, canStillUnlock, fromSleep(30),
        fromBed(30), listAfterStart,
        nothingChangesYet, newTimesWait,
      ].map {
        Line($0, .text)
      }
      + ([
        start, chooseOthers, keepApps(1), keepApps(12), startTonight, startWithoutLocking,
        start("tomorrow at 11:10\u{a0}pm"), start("midnight"),
      ]
      + times.map(lockNow(until:))).map { Line($0, .button) }
      + ([
        nothingLocks, usualLockTimes, appsYouChoose, yourDay, openTheCurtains, beforeTheLock(30),
        beforeTheLock(500), youTurnedItOn, lastReminder, nineHoursBeforeSleep,
        yoursUntil(.init(22, 30)),
        range(.init(lock: .init(23, 10), unlock: .init(7))),
      ]
      + PlanLineKind.allCases.map(name(of:)) + KeptUpBy.allCases.compactMap(because)
      + [PlanLineKind.goOutside, .reminder].compactMap {
        why(PlanLine($0, at: nil, reason: .beforeLock(minutes: 10)))
      }).map { Line($0, .label) }
  }
}
