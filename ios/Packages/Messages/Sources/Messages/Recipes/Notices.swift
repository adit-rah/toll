import Foundation
import Promises

/// What reaches their phone when the app is closed. From the app: one a day and one a night, and
/// the two about a lock that doesn't work, which count toward nothing.
extension Recipe {
  static let notifications = [cannotLock, notChecked, lockedLate, lockReminder, review, askAbout]

  static let cannotLock = Recipe(
    "cannot-lock", [.notification], rank: .broken, about: [.lockFault], off: .onlyiPhone,
    slot: .uncounted, opens: PageID("fix"),
    shows: { context in
      context.fault == .accessOff && context.day == Context.date(of: context.now, context.calendar)
        ? context.forNow : nil
    },
    words: { ($0.words.cannotLock, $0.words.accessOff) })

  /// Planned two days ahead and moved on every time the lock is found fine, so it arrives only
  /// when nothing has run.
  static let notChecked = Recipe(
    "not-checked", [.notification], rank: .broken, about: [.lockFault], off: .onlyiPhone,
    slot: .uncounted,
    shows: { context in
      // Nothing to check on a day that won't lock, such as during a pause.
      guard context.fault == nil, context.lockSpan(of: context.day) != nil,
        context.day == context.today.adding(Numbers.checkAfterDays, in: context.calendar),
        let noon = context.on(context.day, 12)
      else { return nil }
      return DateInterval(start: noon, duration: 3600)
    },
    words: { ($0.words.notChecked, $0.words.openToCheck) })

  static let lockedLate = Recipe(
    "locked-late", [.notification], rank: .broken, about: [.lockFault], off: .onlyiPhone,
    everyDays: 1,
    shows: { context in
      guard context.day == context.today, let late = context.lateNight,
        context.now < late.unlock.addingTimeInterval(12 * 3600),
        (context.history.kinds["locked-late"]?.lastShown ?? .distantPast) < late.lock,
        let at = context.byDay(max(context.now, late.unlock))
      else { return nil }
      return DateInterval(start: at, duration: 3600)
    },
    words: { context in
      context.lateNight.map {
        let at = $0.lock.addingTimeInterval(Double($0.minutes) * 60)
        return (context.words.lockedLate, context.words.late(context.clock(at), $0.minutes))
      }
    })

  static let lockReminder = Recipe(
    "lock-reminder", [.notification], rank: .lastHour, about: [.lockTime, .reminder],
    off: .reminderBeforeLock, slot: .night, opens: PageID("lock-later"),
    shows: { context in
      guard context.snapshot.plan?.line(.reminder) != nil,
        let lock = context.lockSpan(of: context.day)?.lock
      else { return nil }
      return context.span(
        lock.addingTimeInterval(-Double(Numbers.reminderBeforeLockMinutes) * 60), lock)
    },
    words: { ($0.words.locksSoon, $0.words.holdForMore) },
    buttons: { context in
      guard let lock = context.lockSpan(of: context.day)?.lock else { return [] }
      return [
        .say(context.words.tenLater, .lock(.lockLater(lock.addingTimeInterval(600)))),
        .say(context.words.skipTonight, .lock(.skipTonight)),
      ]
    })

  static let review = Recipe(
    "weekly-review", [.notification], rank: .question, about: [.suggestion], off: .weeklyReview,
    everyDays: 7, asks: true, opens: PageID("review"),
    shows: { context in
      guard context.weekday == 1, context.enoughNightsForReview else { return nil }
      // After three left unopened, once a month.
      let skips = context.history.kinds["weekly-review"]?.ignored ?? 0
      if skips >= Numbers.reviewSkipsBeforeMonthly, context.day.day > 7 { return nil }
      let usual =
        context.history.usualOpen
        ?? TimeOfDay(Numbers.reviewDefault.hour, Numbers.reviewDefault.minute)
      guard let at = context.byDay(context.on(context.day, usual.hour, usual.minute))
      else { return nil }
      return DateInterval(start: at, duration: 12 * 3600)
    },
    words: { ($0.words.reviewReady, $0.words.seeHow) })

  /// Planned for its own day only, once the night before is known to have been all right.
  static let askAbout = Recipe(
    "ask-about", [.notification], rank: .question, about: [.question], off: .askAboutTheApp,
    everyDays: Numbers.onceDays, asks: true, opens: PageID("ask-about"),
    shows: { context in
      guard context.day == context.today, context.mayAskAboutTheApp,
        let at = context.byDay(context.on(context.day, 12))
      else { return nil }
      return DateInterval(start: at, duration: 12 * 3600)
    },
    words: { ($0.words.askAbout, $0.words.threeQuestions) })

  /// The same on the home screen, for whoever has no notifications or didn't see it.
  static let askAboutAtHome = ask(
    "ask-about-home", about: [], off: .askAboutTheApp, opens: PageID("ask-about"),
    shows: { $0.mayAskAboutTheApp ? $0.forNow : nil },
    words: { ($0.words.askAbout, $0.words.threeQuestions) })
}

extension Context {
  var today: Night { Self.date(of: now, calendar) }

  /// The night just gone, if its lock came late.
  var lateNight: (lock: Date, unlock: Date, minutes: Int)? {
    guard let record = snapshot.nights.last, case .late(let minutes) = record.start,
      let planned = record.planned, record.night >= snapshot.night.adding(-1, in: calendar)
    else { return nil }
    return (planned.lock, planned.unlock, minutes)
  }

  var enoughNightsForReview: Bool {
    snapshot.nights.filter(\.locked).count >= Numbers.firstReviewNights
  }

  /// A week after they said we may, or later: once, never after a bad night, and never on the Sunday
  /// that brings their first look back.
  var mayAskAboutTheApp: Bool {
    guard let yes = history.askYes, history.kinds["ask-about"]?.answeredAt == nil,
      !situation.contains(.veryShortNight), fact(.calledBad) != true
    else { return false }
    let first = Self.date(of: yes, calendar).adding(Numbers.askAfterDays, in: calendar)
    return day > first || day == first && weekday != 1
  }
}
