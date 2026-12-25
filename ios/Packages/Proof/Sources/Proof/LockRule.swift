import Foundation
import Promises

/// No page says something about the lock that isn't so. Judged from the state the lock is in, not from
/// anyone's answer about what to say in it, so a mistake there doesn't pass here too.
///
/// Each thing on a page is read whole, as drawn, as drawn at large text and as said: a row's "Apps
/// lock" and its "11:00 pm" make one claim.
func lockClaims(_ page: Page, _ now: Snapshot) -> [String] {
  var truth = Truth(now.lock, at: now.now)
  if isSettingUp(page, now.lock) { truth.agreed = lockTimes(now) }
  var found: [String] = []
  for thing in things(page) {
    if truth.areOpen, thing.showsLocked, !thing.readings.contains(where: truth.namesAgreed) {
      found.append("a lock drawn: \(thing.readings)")
    }
    if truth.nothingComes, thing.drawsLockTime { found.append("a lock time drawn") }
    for reading in thing.readings where truth.isUntrue(reading) { found.append(reading) }
  }
  return found
}

/// Setup holds the lock paused until "Start", and shows the times being agreed to.
private func isSettingUp(_ page: Page, _ status: LockStatus) -> Bool {
  guard case .paused(.chosen, until: nil) = status.state else { return false }
  return page.id.rawValue == "setup" || page.id.rawValue.hasPrefix("setup-")
}

/// The hours the lock takes when "Start" resumes it. A page of setup may name these and no others.
private func lockTimes(_ now: Snapshot) -> [TimeOfDay] {
  let span = [now.lock.span?.lock, now.lock.span?.unlock].compactMap { date in
    date.map { now.calendar.dateComponents([.hour, .minute], from: $0) }
      .map { TimeOfDay($0.hour ?? 0, $0.minute ?? 0) }
  }
  return span + (now.usual?.byWeekday.values.flatMap { [$0.lock, $0.unlock] } ?? [])
}

private struct Truth {
  var agreed: [TimeOfDay] = []
  let areShut: Bool
  let areOpen: Bool
  /// No lock is coming, or none tonight.
  let nothingComes: Bool
  /// The next one is real and another day's, so it may be given with its day.
  private var laterDayComes = false
  /// A time with no day means the next one of its kind, so a lock within a day may be given by time.
  private var nextIsWithinADay = false
  private let noTimerToLockAgain: Bool

  init(_ status: LockStatus, at now: Date) {
    switch status.state {
    case .locked, .waiting: (areShut, nothingComes) = (true, false)
    case .open, .due, .overdue, .unlocked: (areShut, nothingComes) = (false, false)
    case .notSetUp, .broken, .away: (areShut, nothingComes) = (false, true)
    case .skipped:
      (areShut, nothingComes, laterDayComes) = (false, true, true)
      nextIsWithinADay = status.span.map { $0.lock.timeIntervalSince(now) < 86_400 } ?? false
    case .paused(_, let until): (areShut, nothingComes, laterDayComes) = (false, true, until != nil)
    }
    // A daytime lock shuts apps whatever the night's lock says.
    areOpen = !areShut && status.daytime.isEmpty
    noTimerToLockAgain = status.hasNoTimerToLock
  }

  func isUntrue(_ said: String) -> Bool {
    var text = said.lowercased()
    // Most words say nothing of a lock, and a walk reads a great many.
    guard text.contains("lock") else { return false }
    text = text.replacingOccurrences(of: "'", with: "’")
    if areOpen, saysShut(text) { return true }
    if areShut, saysOpen(text) { return true }
    if noTimerToLockAgain, text.contains(/\block(s|ing)? again\b|\block again in\b/),
      hasTime(text) || text.hasSuffix(" in")
    {
      return true
    }
    return nothingComes && promisesALock(text) && !namesAgreed(text)
  }

  /// Names a time, and none but the ones being agreed to.
  func namesAgreed(_ said: String) -> Bool {
    let text = said.lowercased()
    let clocks = text.matches(of: /(\d{1,2})(?::(\d{2})|(?=\s*[ap]\.?m\b))(\s*[ap]\.?m)?/)
    var named: [(hour: Int, minute: Int, half: Int?)] = clocks.map {
      (Int($0.1) ?? -1, $0.2.flatMap { Int($0) } ?? 0, $0.3.map { $0.contains("p") ? 12 : 0 })
    }
    if text.contains(/\bmidnight\b/) { named.append((12, 0, 0)) }
    if text.contains(/\bnoon\b/) { named.append((12, 0, 12)) }
    return !named.isEmpty
      && named.allSatisfy { said in
        agreed.contains { time in
          guard time.minute == said.minute else { return false }
          if let half = said.half { return time.hour == said.hour % 12 + half }
          return time.hour % 12 == said.hour % 12
        }
      }
  }

  private func saysShut(_ text: String) -> Bool {
    guard !text.contains(/\bif\b|\bwould\b|\bnot\b|n’t\b/) else { return false }
    return text.contains(
      /\bapps (are |stay |are still |still )?locked\b|\bapps? (is|are) (still |now )?locked\b|\bthey(’re| are) locked\b|\blocked until\b/
    )
  }

  private func saysOpen(_ text: String) -> Bool {
    guard !text.contains(/\bif\b|\bwould\b/) else { return false }
    return text.contains(
      /\bapps (are |stay )?(now )?unlocked\b|\bapps aren’t locked\b|\bnot locked\b|\bnothing will lock\b|\bapps won’t lock\b/
    )
  }

  /// A time for a lock, said as if it comes.
  private func promisesALock(_ text: String) -> Bool {
    guard text.contains(/\block(s|ing)?\b/), hasTime(text) else { return false }
    if text.contains(/\b(no|not|would|skip|skipped|usual|if|were due|never)\b|n’t\b/) {
      return false
    }
    if nextIsWithinADay, !text.contains(/\btonight\b/) { return false }
    let day = /\b(tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b/
    return !(laterDayComes && text.contains(day))
  }

  private func hasTime(_ text: String) -> Bool {
    text.contains(
      /\d{1,2}:\d{2}|\d ?[ap]\.?m\b|\bnoon\b|\bmidnight\b|\btonight\b|\bin \d+ ?(min|minutes?|h|hours?)\b/
    )
  }
}

/// One thing someone reads as a whole: a row, a card, a button, a line of words.
private struct Thing {
  var readings: [String]
  var showsLocked = false
  var drawsLockTime = false

  init(_ value: Any) {
    let said = wholePhrases(value)
    readings = [
      said.map(\.text), said.map { $0.large ?? $0.text }, said.map(\.voice),
    ].map { $0.joined(separator: " ") }
    readings = readings.enumerated().filter { readings.firstIndex(of: $0.element) == $0.offset }
      .map(\.element).filter { !$0.isEmpty }
  }
}

private func things(_ page: Page) -> [Thing] {
  let alone: [Any?] = [page.title, page.lead, page.finePrint, page.corner, page.main]
  var things = alone.compactMap { $0 }.map(Thing.init) + page.others.map(Thing.init)
  for part in page.parts {
    switch part {
    case .rows(let rows): things += rows.map(Thing.init)
    case .group(let heading, let rows): things += [Thing(heading)] + rows.map(Thing.init)
    case .widget(let message, _):
      things.append(Thing([message.title, message.detail].compactMap { $0 }))
      things += message.buttons.map { Thing($0.label) }
    case .steps(let lines), .bullets(let lines): things += lines.map(Thing.init)
    case .choices(_, let choices, _, _), .segments(_, let choices, _):
      things += choices.map(Thing.init)
    default:
      var thing = Thing(part)
      switch part {
      case .bigTime(_, _, _, let locked, _): thing.showsLocked = locked
      case .card(let card): thing.showsLocked = card.locked
      case .timeBar(let bar): thing.drawsLockTime = bar.lock != nil
      default: break
      }
      things.append(thing)
    }
  }
  return things.filter { !$0.readings.isEmpty || $0.showsLocked || $0.drawsLockTime }
}
