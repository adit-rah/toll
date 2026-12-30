import Foundation
import Pages
import Promises
import SetupPages
import Words

extension Changes {
  /// "Your 7:00 am alarm still rings." Nothing for someone with no alarm.
  private static func alarm(_ now: Snapshot) -> String {
    now.alarm.map { " " + words.alarmStillRings(now.sayable($0) ? Format.time($0) : nil) } ?? ""
  }

  /// Nobody's apps lock at once without the button having said so.
  private static func turnOn(_ now: Snapshot) -> PageButton {
    PageButton("on", now.locksOnceTurnedOn ? words.turnOnAndLock : words.turnBackOn, .main)
  }

  private static func backToNormal(_ now: Snapshot, from why: PauseReason) -> PageButton {
    let locks = now.pause?.reason == why && now.locksOnceTurnedOn
    return PageButton("normal", locks ? words.normalAndLock : words.backToNormal, .main)
  }

  static func pause(_ now: Snapshot) -> Page {
    if let pause = now.pause { return paused(pause, now) }
    if Setup.holdsLock(now) {
      return Page(
        .pause, .above, wayOut: .back, title: words.nothingLocks, lead: shared.setupIsntFinished,
        main: goOn)
    }
    if let missing = now.missing {
      return Page(
        .pause, .above, wayOut: .back, title: words.nothingLocks,
        main: missing == .times
          ? PageButton("choose-times", words.setTimes, .main)
          : PageButton("choose-apps", shared.chooseApps, .main))
    }
    var lead = words.appsWontLock
    if let span = now.lock.span {
      switch now.lock.state {
      case .locked, .waiting: lead = words.stayLocked(now.clock(span.unlock))
      // The lock comes back after the 5 minutes, and the pause waits for its end.
      case .unlocked: lead = words.startsAt(now.clock(span.unlock))
      // Nothing is locked yet, and a pause may still be in time.
      default: break
      }
    }
    var choices = [Choice("week", words.oneWeek), Choice("open", words.untilTurnedOn)]
    // A lock that's on isn't opened from here, and a night can't be skipped twice.
    if !now.lock.isNight, now.lock.state != .skipped, now.locksThisEvening {
      choices.insert(
        Choice(
          "tonight", words.tonightOnly, detail: words.stillLocksToday(now.daytimeToday.map(\.name))),
        at: 0)
    }
    return Page(
      .pause, .above, wayOut: .back, title: words.pauseQuestion,
      lead: (lead + alarm(now)).phrase,
      parts: [.choices(id: "pause", choices, chosen: [], many: false)])
  }

  private static func paused(_ pause: Pause, _ now: Snapshot) -> Page {
    let until = pause.until.map { Format.day($0, now: now.now, in: now.calendar) }
    if pause.waits {
      return Page(
        .pause, .above, wayOut: .back, title: words.startsAfter,
        lead: words.startsThen(until: until),
        main: PageButton("dont-pause", words.dontPause, .main))
    }
    return Page(
      .pause, .above, wayOut: .back, title: words.isPaused, lead: words.pausedUntil(until),
      main: turnOn(now))
  }

  private static var goOn: PageButton { PageButton("setup", shared.continueSetup, .main) }

  static func pausedOpen(_ now: Snapshot) -> Page {
    if Setup.holdsLock(now) {
      let held = Part.bigTime(
        above: shared.setupIsntFinished, value: words.nothingLocks, below: nil, locked: false,
        opens: nil)
      return Page(.pausedOpen, .home, parts: [held], main: goOn, tab: .tonight)
    }
    // Opened again after it was turned back on.
    guard let pause = now.pause, !pause.waits, pause.until == nil else {
      return Page(
        .pausedOpen, .home,
        parts: [
          .bigTime(
            above: words.locking, value: now.pause == nil ? words.on : words.isPausedShort,
            below: nil, locked: false, opens: nil)
        ],
        main: PageButton("no-help", shared.ok, .main), tab: .tonight)
    }
    return Page(
      .pausedOpen, .home,
      parts: [
        .bigTime(
          above: words.offUntil, value: words.youTurnItOn, below: words.wontLock, locked: false,
          opens: nil),
        .heading(words.whatDidntWork),
        .choices(
          id: "why",
          [
            Choice("time", words.theTime), Choice("apps", words.theApps),
            Choice("no-help", words.didntHelp),
          ], chosen: [], many: false),
      ],
      main: turnOn(now), tab: .tonight)
  }

  // MARK: - Something's changed

  static func whatsChanged(_ now: Snapshot) -> Page {
    func one(_ id: String, _ name: Phrase, _ situation: Situation) -> Choice {
      let since = now.situation.contains(situation) ? now.since(situation) : nil
      let detail = since.map { words.since(Format.monthDay($0, in: now.calendar)) }
      let on = now.situation.contains(situation) ? words.on : nil
      return Choice(id, name, detail: detail ?? on)
    }
    let all = [
      one("baby", words.newBaby, .newBaby), one("ill", words.imIll, .ill),
      one("away", words.imAway, .away), one("hard-time", words.hardTime, .hardTime),
      one("shifts", words.shifts, .shifts), one("big", words.somethingBig, .somethingBig),
      one("ramadan", words.ramadan, .ramadan),
    ]
    return Page(
      .whatsChanged, .list, wayOut: .back, title: words.whatChanged, lead: words.chooseOne,
      // Seven boxes are too much at night, when a page has three at most.
      parts: [
        now.lock.isNight
          ? .rows(all.map { Row($0.id, $0.name, detail: $0.detail, end: .opens(nil)) })
          : .choices(id: "changed", all, chosen: [], many: false)
      ])
  }

  static func ill(_ now: Snapshot) -> Page {
    if !now.situation.contains(.ill), !now.canLock {
      // There's no lock to keep or to pause.
      return Page(
        .ill, .above, wayOut: .back, title: words.ill(since: nil),
        lead: words.stopUntilBetter.phrase, main: PageButton("keep-locking", shared.ok, .main))
    }
    guard now.situation.contains(.ill) else {
      return Page(
        .ill, .above, wayOut: .back, title: words.stillLock,
        lead: (words.stopUntilBetter + alarm(now)).phrase,
        main: PageButton(
          "keep-locking", now.locksOnceTurnedOn ? words.turnOnAndLock : words.keepLocking, .main),
        others: [PageButton("until-better", words.pauseUntilBetter, .outline)])
    }
    return Page(
      .ill, .above, wayOut: .back,
      title: words.ill(since: now.since(.ill).map { Format.monthDay($0, in: now.calendar) }),
      lead: ([words.stopUntilBetter] + locks(now)).joined(separator: " ").phrase,
      main: backToNormal(now, from: .ill))
  }

  /// Nothing when no lock is coming for another reason. The home screen says which.
  private static func locks(_ now: Snapshot) -> [String] {
    switch now.pause {
    case .some(let pause) where pause.waits: [words.pauseStartsAfter]
    case .some: [words.wontLock.text]
    case nil: now.lock.outlook.willLock ? [words.appsStillLock] : []
    }
  }

  static func away(_ now: Snapshot) -> Page {
    guard now.situation.contains(.away) else {
      var choices = [Choice("unknown", words.dontKnow)]
      // A wheel has no place on a page at night.
      if !now.lock.isNight { choices.insert(Choice("other", words.anotherDay), at: 0) }
      if let day = now.likelyBack?.noon(in: now.calendar) {
        choices.insert(Choice("day", date(day, now)), at: 0)
      }
      return Page(
        .away, .above, wayOut: .back, title: words.whenBack,
        lead: ([words.stopUntilThen] + locks(now)).joined(separator: " ").phrase,
        parts: [.choices(id: "back", choices, chosen: [], many: false)])
    }
    let back = now.own[.back]?.noon(in: now.calendar)
    let ends =
      back.map {
        words.back(date($0, now).text, tests: !now.situation.contains(.healthCaution))
      } ?? words.stopWhileAway
    return Page(
      .away, .above, wayOut: .back,
      title: words.away(since: now.since(.away).map { Format.monthDay($0, in: now.calendar) }),
      lead: ([ends] + locks(now)).joined(separator: " ").phrase,
      main: backToNormal(now, from: .away),
      others: now.lock.isNight ? [] : [PageButton("change-day", words.changeDay, .outline)])
  }

  static func awayDay(_ state: State, _ now: Snapshot) -> Page {
    if now.lock.isNight {
      return Page(.awayDay, .above, wayOut: .back, title: words.whenBack, lead: words.dayTomorrow)
    }
    let first = now.firstDayBack
    return Page(
      .awayDay, .list, wayOut: .back, title: words.whenBack, lead: words.endsByItself,
      parts: [.dayPicker(id: "day", name: words.dayBack, value: state.day ?? first, from: first)],
      main: PageButton("save", shared.save, .main))
  }

  /// "Sunday, January 3", also for a day this week.
  private static func date(_ day: Date, _ now: Snapshot) -> Phrase {
    "\(Format.weekday(day, in: now.calendar)), \(Format.monthDay(day, in: now.calendar))".phrase
  }
}
