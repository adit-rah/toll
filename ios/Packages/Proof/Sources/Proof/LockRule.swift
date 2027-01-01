import Foundation
import Pages
import Promises

/// No page says something about the lock that isn't so. Judged from the state the lock is in, not from
/// anyone's answer about what to say in it, so a mistake there doesn't pass here too.
///
/// Each thing on a page is read whole, as drawn, as drawn at large text and as said: a row's "Apps
/// lock" and its "11:00 pm" make one claim.
func lockClaims(_ page: Page, _ now: Snapshot) -> [String] {
  var truth = Truth(now.lock, at: now.now, in: now.calendar)
  truth.mayNameTimes = isSettingUp(page, now.lock)
  var found: [String] = []
  for thing in things(page) {
    let givesATime = truth.mayNameTimes && thing.readings.contains(where: truth.hasTime)
    if truth.areOpen, thing.showsLocked, !givesATime {
      found.append("a lock drawn: \(thing.readings)")
    }
    if truth.nothingComes, !truth.mayNameTimes, thing.drawsLockTime {
      found.append("a lock time drawn")
    }
    for reading in thing.readings where truth.isUntrue(reading, onButton: thing.isButton) {
      found.append(reading)
    }
  }
  return found
}

/// Setup shows the times being agreed to before there is a lock. No walk here has the real plan, so
/// that they are the ones the lock takes is for setup's own tests.
private func isSettingUp(_ page: Page, _ status: LockStatus) -> Bool {
  switch status.state {
  case .notSetUp, .paused(.chosen, until: nil):
    page.id.rawValue == "setup" || page.id.rawValue.hasPrefix("setup-")
  default: false
  }
}

private let months = [
  "january", "february", "march", "april", "may", "june", "july", "august", "september",
  "october", "november", "december",
]

private struct Truth {
  var mayNameTimes = false
  let areShut: Bool
  let areOpen: Bool
  /// No lock is coming, or none tonight.
  let nothingComes: Bool
  /// The next one is real and another day's, so it may be given with its day.
  private var laterDayComes = false
  /// A time with no day means the next one of its kind, so a lock within a day may be given by time.
  private var nextIsWithinADay = false
  /// The dates a lock can next be said to come on, as "december 30".
  private var comesOn: Set<String> = []
  private let noTimerToLockAgain: Bool
  /// Tonight's lock was skipped and the skip can be taken back: offering that names tonight's time.
  private var isSkipped = false
  /// Lock now works while the lock is skipped or paused: a tap ends that and locks.
  private var lockNowWorks = false

  init(_ status: LockStatus, at now: Date, in calendar: Calendar) {
    var next = status.span.map { [$0.lock] } ?? []
    // A lock after midnight belongs to the evening before.
    next += next.compactMap { calendar.date(byAdding: .hour, value: -12, to: $0) }
    if case .paused(_, let until?) = status.state { next = [until] }
    comesOn = Set(
      next.map {
        let month = months[calendar.component(.month, from: $0) - 1]
        return "\(month) \(calendar.component(.day, from: $0))"
      })
    switch status.state {
    case .locked, .waiting: (areShut, nothingComes) = (true, false)
    case .open, .due, .overdue, .unlocked: (areShut, nothingComes) = (false, false)
    case .notSetUp, .broken, .away: (areShut, nothingComes) = (false, true)
    case .skipped:
      (areShut, nothingComes, laterDayComes) = (false, true, true)
      (isSkipped, lockNowWorks) = (true, true)
      nextIsWithinADay = status.span.map { $0.lock.timeIntervalSince(now) < 86_400 } ?? false
    case .paused(_, let until):
      (areShut, nothingComes, laterDayComes) = (false, true, until != nil)
      lockNowWorks = true
    }
    // A daytime lock shuts apps whatever the night's lock says.
    areOpen = !areShut && status.daytime.isEmpty
    noTimerToLockAgain = status.hasNoTimerToLock
  }

  func isUntrue(_ said: String, onButton: Bool) -> Bool {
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
    // A button that locks now names how long for: that's what a tap does, not what's coming.
    if onButton, lockNowWorks, text.starts(with: /lock (apps )?now\b/) { return false }
    return nothingComes && !mayNameTimes && promisesALock(text)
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
    if isSkipped, text.contains(/\bafter all\b/) { return false }
    if nextIsWithinADay, !text.contains(/\btonight\b/) { return false }
    let day = /\b(tomorrow|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b/
    let date =
      /\b(january|february|march|april|may|june|july|august|september|october|november|december)\s\d{1,2}\b/
    if laterDayComes, let named = text.firstMatch(of: date) {
      return !comesOn.contains(named.0.split(whereSeparator: \.isWhitespace).joined(separator: " "))
    }
    return !(laterDayComes && text.contains(day))
  }

  func hasTime(_ text: String) -> Bool {
    text.lowercased().contains(
      /\d{1,2}:\d{2}|\d ?[ap]\.?m\b|\bnoon\b|\bmidnight\b|\btonight\b|\bin \d+ ?(min|minutes?|h|hours?)\b/
    )
  }
}

/// One thing someone reads as a whole: a row, a button, a line of words.
private struct Thing {
  var readings: [String]
  var showsLocked = false
  var drawsLockTime = false
  var isButton = false

  init(_ value: Any) {
    var value = value
    if case .button(let button) = value as? Part { value = button }
    isButton = value is PageButton
    // Beside a time it says when apps lock, as the plan does, and not that they are.
    if let row = value as? Row { showsLocked = row.locked && row.time == nil }
    let said = wholePhrases(value)
    readings = [
      said.map(\.text), said.map { $0.large ?? $0.text }, said.map(\.voice),
    ].map { $0.joined(separator: " ") }
    readings = readings.enumerated().filter { readings.firstIndex(of: $0.element) == $0.offset }
      .map(\.element).filter { !$0.isEmpty }
  }
}

private func things(_ page: Page) -> [Thing] {
  let alone: [Any?] = [page.above, page.title, page.lead, page.finePrint, page.corner, page.main]
  var things = alone.compactMap { $0 }.map(Thing.init) + page.others.map(Thing.init)
  for part in page.parts {
    switch part {
    case .rows(let rows): things += rows.map(Thing.init)
    case .pair: things += part.buttons.map(Thing.init)
    case .group(let heading, let rows): things += [Thing(heading)] + rows.map(Thing.init)
    case .widget(let message, _):
      things.append(Thing([message.title, message.detail].compactMap { $0 }))
      things += message.buttons.map { Thing($0.label) }
    case .steps(let lines), .bullets(let lines): things += lines.map(Thing.init)
    // A time being picked is someone's answer, not a claim. One that only shows a time is read.
    case .steppers(let steppers): things += steppers.filter { !$0.steps }.map(Thing.init)
    case .choices(_, let choices, _, _), .segments(_, let choices, _):
      things += choices.map(Thing.init)
    default:
      var thing = Thing(part)
      switch part {
      case .bigTime(_, _, _, let locked, _): thing.showsLocked = locked
      case .timeBar(let bar): thing.drawsLockTime = bar.lock != nil
      default: break
      }
      things.append(thing)
    }
  }
  return things.filter { !$0.readings.isEmpty || $0.showsLocked || $0.drawsLockTime }
}
