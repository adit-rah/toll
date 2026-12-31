import Foundation
import Pages
import Promises
import SetupPages
import Words

/// The list of locks, and the night lock. During a lock neither gives a time but the lock's own.
extension LockSettings {
  private static func clock(_ time: TimeOfDay) -> String { Format.time(time) }

  private static func weekendLine(_ usual: UsualHours, _ words: LockSettingsWords) -> String? {
    guard let week = hours(.weeknights, usual), let end = hours(.weekend, usual), week != end
    else { return nil }
    let later = (end.lock.minutes - week.lock.minutes + 1440) % 1440
    let same = (end.unlock.minutes - week.unlock.minutes + 1440) % 1440 == later
    guard same, later > 0, later <= 12 * 60 else {
      return words.otherWeekend(Format.range(end.lock, end.unlock))
    }
    return words.later(Format.length(minutes: later).text)
  }

  static func lockedApps(_ state: State, _ now: Snapshot, _ words: LockSettingsWords) -> Page {
    let night = now.lock.isNight
    var detail: String?
    if case .wontLock(let why) = now.lock.outlook {
      detail = off(why, now, words).text
    } else if !night, let usual = now.usual, let week = hours(.weeknights, usual) {
      let range = Format.range(week.lock, week.unlock)
      detail = weekendLine(usual, words).map { "\(range)\n\($0)" } ?? range
    }
    var locks = [
      lockRow("night", words.night, detail.map { Phrase($0) }, apps: now.lock.apps, of: .night)
    ]
    for lock in now.daytime {
      locks.append(
        lockRow(
          daytimeID(lock), Phrase(lock.name), night ? nil : dayCard(lock, now, words),
          apps: now.lock.daytimeApps[lock.id] ?? now.lock.apps, of: .daytime(lock.id)))
    }
    var parts: [Part] = [.rows(locks)]
    if !night, let gone = state.deleted, !now.daytime.contains(where: { $0.id == gone.lock.id }),
      let until = gone.until(in: now.calendar), now.now < until,
      now.after(.saveDaytime(gone.lock)) != nil
    {
      parts.append(.note(words.wasDeleted(gone.lock.name)))
      parts.append(.undo(id: "undo-delete", words.undo, until: until))
    }
    parts.append(.note(words.callsAlwaysWork))
    let add = night ? [] : [PageButton("add", words.addAnother, .quiet)]
    return Page(
      .lockedApps, .list, wayOut: .back, title: words.lockedApps, parts: parts, others: add)
  }

  /// A lock: the line that opens it, with the icons of its apps under it.
  private static func lockRow(
    _ id: String, _ name: Phrase, _ detail: Phrase?, apps: Int, of: AppsOf
  ) -> Row {
    let icons = min(apps, Numbers.cardSquares)
    return Row(
      id, name, detail: detail, below: icons > 0 ? .apps(shown: icons, of: of) : nil)
  }

  static func daytimeID(_ lock: DaytimeLock) -> String { "daytime-\(lock.id.uuidString)" }

  private static func dayCard(
    _ lock: DaytimeLock, _ now: Snapshot, _ words: LockSettingsWords
  ) -> Phrase {
    var said = [Format.range(lock.from, lock.to), dayNames(lock.weekdays, now, words).text]
    if lock.weekdays == [2, 3, 4, 5, 6] { said[1] = words.weekdays.text }
    if let place = now.places.first(where: { $0.id == lock.place }) {
      // "The library" reads as "at the library" in the middle of a sentence.
      let name = place.name.hasPrefix("The ") ? "t" + place.name.dropFirst() : place.name
      said.append(words.at(name))
    }
    if !lock.on { said.append(words.off.text) }
    if now.lock.skippedToday.contains(lock.id) { said.append(words.skippedToday.text) }
    return Phrase(said.joined(separator: ", "))
  }

  static func nightLock(_ now: Snapshot, _ words: LockSettingsWords) -> Page {
    let night = now.lock.isNight
    let week = hours(.weeknights, now.usual)
    // With nothing coming, a time beside "Locks at" would read as a promise.
    let comes =
      switch now.lock.state {
      case .skipped, .paused, .away, .broken, .notSetUp: false
      default: now.lock.outlook.willLock
      }
    // The rows give the usual times, so they aren't said again over them. Tonight's own are.
    var lead = lead(now, week, words)
    if comes, now.lock.tonight == nil, case .locks = now.lock.outlook { lead = nil }
    let planned = now.plan?.lines.first { $0.kind == .lock }
    var before: Phrase?
    if !night, comes, let planned, case .beforeSleep(let minutes) = planned.reason,
      let week, !week.byHand, planned.time == week.lock
    {
      before = words.beforeYouSleep(minutes)
    }
    var parts: [Part] = [
      .rows([
        Row(
          "lock", comes ? words.locksAt : words.usualLock, detail: before,
          end: .opens(night ? nil : week.map { Phrase(clock($0.lock)) })),
        Row(
          "unlock", comes ? words.unlocksAt : words.usualUnlock,
          end: .opens(night ? nil : week.map { Phrase(clock($0.unlock)) })),
        Row("weekend", words.weekend, end: .opens(night ? nil : weekendValue(now, words))),
      ])
    ]
    if case .newTimes = now.lock.waiting { parts.append(.note(words.startTomorrow)) }

    let limit = now.rules.unlocksAWeek
    let more = now.lock.apps - Numbers.appSquares
    let shown = min(now.lock.apps, Numbers.appSquares)
    let andMore = more > 0 ? words.andMore(more) : nil
    if night {
      parts += [.heading(words.apps), .appNames(shown: shown, more: andMore)]
      parts.append(.note(words.appsAfterUnlock))
    }
    let apps = Row("choose-apps", words.apps, end: .apps(shown: shown, more: andMore))
    parts.append(
      .rows(
        (night ? [] : [apps]) + [
          Row("always-open", words.alwaysOpen),
          Row(
            "unlocks", words.unlocksAllowed, end: .opens(limit.map(words.aWeek) ?? words.noLimit)),
          Row("reminder", words.shared.reminder, end: .opens(night ? nil : reminder(now, words))),
        ]))
    parts.append(
      .rows([
        Row(
          "only-at-home", words.onlyAtHome,
          end: .opens(night ? nil : now.rules.onlyAtHome ? words.on : words.off)),
        Row("other-ways", words.otherWays),
      ]))
    // No switch is offered to someone half asleep.
    if !night { parts.append(.rows(LockFeel.rows(now.own, words))) }
    parts.append(.note(limit.map(words.urgentAlways) ?? words.urgentAlwaysWorks))
    return Page(.nightLock, .list, wayOut: .back, title: words.nightLock, lead: lead, parts: parts)
  }

  /// "10 min before" the lock, or the reminder's own time where the plan has no lock to count from.
  private static func reminder(_ now: Snapshot, _ words: LockSettingsWords) -> Phrase? {
    guard let at = now.plan?.line(.reminder)?.time else { return nil }
    if let lock = now.plan?.line(.lock)?.time {
      let minutes = (lock.minutes - at.minutes + 1440) % 1440
      if (1..<60).contains(minutes) { return words.minutesBefore(minutes) }
    }
    return Phrase(clock(at))
  }

  private static func off(
    _ why: LockOutlook.Why, _ now: Snapshot, _ words: LockSettingsWords
  ) -> Phrase {
    Setup.holdsLock(now) ? words.shared.setupIsntFinished : words.wontLock(why)
  }

  /// What's true of the lock now: its times only when a lock will really come of them.
  private static func lead(
    _ now: Snapshot, _ week: UsualHours.Hours?, _ words: LockSettingsWords
  ) -> Phrase? {
    switch now.lock.outlook {
    case .locked(let span): span.map { words.lockedUntil(now.clockText($0.unlock)) }
    case .due: words.notLockedYet
    case .unlocked, .overdue: words.appsAreUnlocked
    case .wontLock(let why): off(why, now, words)
    case .locks(let span):
      // Tonight's own times where the lock names them: a weekend's differ from a school night's.
      if let span {
        words.locks(now.lock.apps, from: now.clockText(span.lock), to: now.clockText(span.unlock))
      } else {
        week.map { words.locks(now.lock.apps, from: clock($0.lock), to: clock($0.unlock)) }
      }
    }
  }

  private static func weekendValue(_ now: Snapshot, _ words: LockSettingsWords) -> Phrase? {
    guard let week = hours(.weeknights, now.usual), let end = hours(.weekend, now.usual) else {
      return nil
    }
    if week == end { return words.same }
    let later = (end.lock.minutes - week.lock.minutes + 1440) % 1440
    let same = (end.unlock.minutes - week.unlock.minutes + 1440) % 1440 == later
    return same && later > 0 && later <= 12 * 60
      ? words.hourLater(Format.length(minutes: later).text)
      : Phrase(Format.range(end.lock, end.unlock))
  }
}

extension Snapshot {
  func clockText(_ date: Date) -> String { Format.time(date, in: calendar) }
}
