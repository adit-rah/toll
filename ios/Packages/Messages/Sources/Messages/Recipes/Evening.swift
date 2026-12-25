import Foundation
import Promises

extension Recipe {
  static let evening = [freeTime, writeTasks, dimLights, lastHour, lockTime]

  static let freeTime = Recipe(
    "free-time", [.line], rank: .freeTime, about: [.reminder], off: .planLines,
    needs: [.appsUnlocked, .planLine(.freeTime)],
    shows: { context in
      context.during(context.snapshot.freeTime?.start, context.snapshot.freeTime?.end)
    },
    words: { context in
      context.snapshot.freeTime.map { (context.words.freeUntil(context.clock($0.end)), nil) }
    })

  /// When free time ends, for someone with the tasks line who hasn't written any.
  static let writeTasks = Recipe(
    "write-tasks", [.line], rank: .freeTime, about: [.reminder], off: .planLines,
    needs: [.appsUnlocked, .lockWillRun, .planLine(.tomorrowsTasks)], opens: PageID("tasks-ask"),
    shows: { context in
      guard !context.snapshot.tasks.contains(where: { $0.night == context.snapshot.night })
      else { return nil }
      // From the end of free time until the lock, or from its own time without any. It says
      // "tomorrow", so it stops while it's still today.
      guard let lock = context.lockSpan(of: context.snapshot.night)?.lock,
        let latest = context.on(context.day, Numbers.sayTomorrowUntilHour)
      else { return nil }
      return context.during(
        context.snapshot.freeTime?.end ?? context.moment(.tomorrowsTasks)?.at, min(lock, latest))
    },
    words: { context in
      context.wakeAfterTonight.map {
        (context.words.writeTasks, context.words.seeThem(context.clock($0)))
      }
    },
    buttons: { context in
      [
        .open(context.words.writeThem, "tasks"),
        .say(context.words.notTonight, .answer(message: "write-tasks", .notNow)),
      ]
    })

  static let dimLights = Recipe(
    "dim-lights", [.line], rank: .plan, about: [.reminder], off: .planLines,
    needs: [.appsUnlocked, .lockWillRun, .planLine(.dimLights)],
    shows: { context in
      let at = context.moment(.dimLights)?.at
      return context.during(at, at?.addingTimeInterval(Double(Numbers.lineMinutes) * 60))
    },
    words: { ($0.words.dimLights, nil) })

  static let lastHour = Recipe(
    "last-hour", [.line], rank: .lastHour, about: [.lockTime], off: .onlyiPhone,
    needs: [.appsUnlocked, .lockWillRun],
    shows: { context in
      guard context.lock.state == .open, let span = context.span else { return nil }
      return context.during(
        span.lock.addingTimeInterval(-Double(Numbers.lastHourMinutes) * 60), span.lock)
    },
    words: { context in
      context.span.map { (context.words.lockAt(context.clock($0.lock)), nil) }
    },
    buttons: { [.say($0.words.lockNow, .lock(.lockNow(from: .widget)))] })

  static let lockTime = Recipe(
    "lock-time", [.line], rank: .lockTime, about: [.lockTime], off: .onlyiPhone,
    shows: { context in
      // Once the time has passed with no lock recorded, it gives the time and never "locked".
      let due = context.lock.state == .due
      guard due || context.lock.state == .open, let span = context.span else { return nil }
      return context.during(.distantPast, due ? span.unlock : span.lock)
    },
    words: { context in
      context.span.map { (context.words.lockAt(context.clock($0.lock)), nil) }
    })
}

extension Context {
  /// When apps unlock after tonight's lock.
  var wakeAfterTonight: Date? { lockSpan(of: snapshot.night)?.unlock }
}
