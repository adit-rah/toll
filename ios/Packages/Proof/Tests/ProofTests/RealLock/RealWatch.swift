import Foundation
import Promises

@testable import LockRules

/// One fault, with what led to it.
struct RealFault: Sendable {
  let kind: String
  let what: String
  let steps: [String]
}

/// The three promises, judged after every wake by the seconds nobody can change.
struct RealWatch {
  private(set) var faults: [RealFault] = []
  private var told: [String] = []
  private var met: Set<String> = []
  /// The end of what's shut, as first said.
  private var promised: Double?
  /// The last daytime lock's end, as last read: it may hold apps with no file to say so.
  private var byDayEnd = 0.0
  /// "It's urgent" keeps apps open until then, unless the person asks for them shut.
  private var openUntil: Double?
  /// The night's "It's urgent" count a tap on the way out should leave, once the lock has looked.
  private var owed: (since: Date, urgent: Int, tapped: Date)?
  /// The last urgent unlock, and until when an hour of help may be open.
  private var lastUrgent = -Double.infinity
  private var helpUntil = 0.0
  /// Help was asked for when nothing could lock within the hour, so the lock kept none. A command, a
  /// flight or a clock change may then bring a lock into it. With nothing touched, one is a fault.
  private var helpUnkept: Double?
  private var helpAt: Date?
  private var setSince = false
  private var restartedSince = false
  /// What this phone has done to the lock so far, so a fault says what it takes to happen.
  private var done: Set<String> = []

  /// What was true of the phone as the wake began: what a status may give as its reason.
  struct Before {
    var wasShut = false
    var saidLocked = false
    var couldRead = true
    var isRefusing = false
  }

  static func canRead(_ phone: FakePhone) -> Bool {
    switch phone.peek() {
    case .book, .newer: true
    default: false
    }
  }

  mutating func step(_ what: String) {
    told.append(what)
    if told.count > 16 { told.removeFirst() }
  }
  /// The way out asks only iPhone. Without its timer nothing is left that says it was used: the next
  /// look may lock again, and no record has it.
  mutating func wayOut(
    locksAgainIn seconds: Double?, isShut: Bool, real: Double, wall: Date,
    counting: (since: Date, urgent: Int)?
  ) {
    did("way out")
    if isShut { fault("the way out left apps shut", "") }
    promised = nil
    openUntil = seconds.map { real + $0 }
    guard seconds != nil, let night = counting else {
      owed = nil
      return
    }
    // In an open hour of help it unlocks nothing, so it isn't counted.
    if real < helpUntil {
      owed = nil
      return
    }
    // Two taps before any look are two. Within a minute of another urgent unlock it's the same tap.
    let before = owed?.since == night.since ? owed?.urgent : nil
    let isSameTap = real - lastUrgent < 60
    owed = (night.since, (before ?? night.urgent - 1) + (isSameTap ? 0 : 1), wall)
    lastUrgent = real
  }

  mutating func wayOutBegins() {
    promised = nil
    openUntil = nil
  }

  mutating func moved() { helpUnkept = nil }

  mutating func clockSet() {
    helpUnkept = nil
    owed = nil
    // A step of up to an hour may stretch or shorten what's left.
    if helpUntil > 0 { helpUntil += 3600 }
    openUntil = nil
    setSince = true
    done.insert("clock")
  }
  mutating func did(_ what: String) { done.insert(what) }
  mutating func restarted() {
    helpUnkept = nil
    owed = nil
    openUntil = nil
    restartedSince = true
  }
  mutating func lostTheFile() {
    owed = nil
    done.insert("file")
    promised = nil
  }
  /// iPhone voids the chosen apps when access goes, so "apps gone" is true from then on.
  private var accessWasOff = false
  mutating func accessChanged(to access: Access) {
    accessWasOff = accessWasOff || access != .allowed
    promised = nil
  }

  private static func isSettingUp(_ ask: LockCommand?) -> Bool {
    if case .choose = ask { true } else { false }
  }

  mutating func fault(_ kind: String, _ what: String) {
    let kind = done.isEmpty ? kind : "\(kind) [after \(done.sorted().joined(separator: "+"))]"
    guard met.insert(kind).inserted else { return }
    faults.append(RealFault(kind: kind, what: what, steps: told))
  }

  mutating func judge(
    _ phone: FakePhone, _ result: LockResult?, _ ask: LockCommand?, _ before: Before,
    wake: LockWake, real: Double, wall: Date
  ) {
    let isShut = phone.isShut()
    // "It's urgent" and "I'm up" always work. Too early to be up is the one "no" there is.
    if ask == .unlockForHelp {
      if case .refused = result?.answer { fault("help refused", "after \(wake)") }
      if !isShut {
        let book = result?.book ?? LockBook()
        if book != LockBook(), book.unlock?.isForHelp != true {
          helpUnkept = real + 3600
        } else {
          openUntil = max(openUntil ?? 0, real + 3600)
          helpUntil = max(helpUntil, real + 3600)
        }
      }
      helpAt = wall
    }
    // Nothing is written down about the hour of help.
    if let helpAt, let note = result?.book.note,
      note.unlockedAt.contains(where: {
        abs($0.timeIntervalSince(helpAt)) < 1 || $0 == .distantPast
      })
    {
      fault("the hour of help is in the night's record", "\(note.unlockedAt)")
    }
    // "I'm up" ends a night. A daytime lock on its own isn't one.
    let isUp = ask == .imUp && result?.book.night != nil
    if isShut, ask == .unlock(.urgent) || ask == .unlockForHelp || isUp {
      var tooEarly = false
      if case .refused(.tooEarly, _) = result?.answer { tooEarly = true }
      if !tooEarly { fault("urgent or I'm up left apps shut", "\(phone.saved)") }
    }
    if ask == .lockAgain || ask == .deleteEverything, case .done = result?.answer { helpUntil = 0 }
    // A tap made after the way out is one more. The stuck one carries the way out's own time.
    if ask == .unlock(.urgent) {
      if let tapped = owed?.tapped, wall > tapped, real >= helpUntil { owed?.urgent += 1 }
      if case .done = result?.answer, !isShut { lastUrgent = real }
    }
    // The first look with everything to hand takes the way out in. With its list of timers hidden, a
    // look knows only of the way out whose timer called it.
    let isListHidden = (phone as? MadeUpIPhone)?.hidesTimers == true
    if let owed, let result, result.book != LockBook(), phone.canWrite, before.couldRead,
      !isListHidden
    {
      if let night = result.book.night, night.since == owed.since, let note = result.book.note,
        note.urgent != owed.urgent
      {
        fault("urgent counted wrong after the way out", "\(note.urgent), not \(owed.urgent)")
      }
      self.owed = nil
    }
    if let ask, ask != .unlockForHelp { helpUnkept = nil }
    if let helpUnkept, isShut, real < helpUnkept - 61 {
      fault("locked in the hour of help with nothing touched", "after \(wake)")
    }
    switch ask {
    case .lockNow, .resume, .useUsualTonight, .lockAgain, .undo, .choose, .deleteEverything:
      openUntil = nil
    default: break
    }
    if let openUntil, isShut, real < openUntil - 61 {
      fault("urgent didn't keep apps open", "\(Int(openUntil - real)) s short, after \(wake)")
    }
    if ask == .unlock(.urgent), !isShut, case .done = result?.answer {
      openUntil = max(openUntil ?? 0, real + 300)
    }
    // What a page shows, and what a widget would read by itself.
    let widget = LockRun(phone, in: phone.calendar).status(at: wall)
    let status = result?.status ?? widget
    for one in [status, widget] where one.isLocked != isShut {
      fault("says one thing and does another", "says \(one.state), phone \(phone.shield)")
    }
    // A daytime lock ends when it says, and is never longer than any lock may be.
    for day in status.daytime where isShut {
      let left = day.until.timeIntervalSince(wall)
      if left < -60 || left > 14 * 3600 {
        fault("a daytime lock past its end", "\(Int(left)) s left after \(wake)")
      }
      if !phone.timers.values.contains(where: { $0.timer.frees(day.until, in: phone.calendar) }) {
        fault("a daytime lock with no timer to open", "until \(day.until.ISO8601Format())")
      }
    }
    if let result, result.book != LockBook() {
      byDayEnd = status.daytime.map { real + $0.until.timeIntervalSince(wall) }.max() ?? 0
    }
    let isTrue = isSaidRightly(status, phone, before, ask)
    if !isTrue { fault("says a fault there isn't", "\(status.state) after \(wake)") }
    if status.hasNoTimerToLock, phone.canWrite, before.couldRead, !before.isRefusing {
      fault("says nothing will lock again, and it will", "\(status.state) after \(wake)")
    }
    switch status.state {
    // Any true fault tells them the lock isn't doing its job.
    case .broken, .notSetUp: break
    default:
      if phone.access != .allowed { fault("access off isn't said", "\(status.state)") }
    }
    if isShut, case .book(let written, _) = phone.peek(), !written.isAnythingOn {
      fault("shut and not written down", "after \(wake)")
    }

    // What's left is about the night's lock: apps a daytime lock alone holds aren't its.
    if isShut, !status.daytime.isEmpty, result?.book.night == nil {
      promised = nil
      return
    }
    judgeNight(
      phone, result, ask, before, isShut: isShut, isTrue: isTrue, status: status,
      wake: wake, real: real, wall: wall)
  }

  private mutating func judgeNight(
    _ phone: FakePhone, _ result: LockResult?, _ ask: LockCommand?, _ before: Before, isShut: Bool,
    isTrue: Bool, status: LockStatus, wake: LockWake, real: Double, wall: Date
  ) {
    // With daytime locks on, the status gives the hours of everything that's on.
    let hours = result?.book.night?.span ?? status.span
    var refused = false
    if case .refused = result?.answer { refused = true }
    // The way out's own minutes are the person's too, before any look has written them down.
    let isWayOut = [openUntil, helpUnkept].contains { $0.map { real < $0 } ?? false }
    var persons = isWayOut
    switch ask {
    case .imUp, .unlock(.urgent), .unlockForHelp: persons = true
    case .undo, .deleteEverything, .endEarlyLock: persons = persons || !refused
    default: break
    }
    var isForAWhile = result?.book.unlock?.isOpen == true
    if case .unlocked = status.state { isForAWhile = true }

    // Opening early is right only when the person asked, or with a true fault said.
    var isSaidBroken = false
    if case .broken = status.state { isSaidBroken = isTrue }
    // The clock set and then a restart: nobody can tell how long is left.
    let clockUnknown = setSince && restartedSince
    // Nor what end was promised: the next one is worked out from the clock as it now reads.
    if clockUnknown { promised = nil }
    if result != nil { (setSince, restartedSince) = (false, false) }
    if !isShut, !isForAWhile, !persons, !isSaidBroken, !clockUnknown, phone.access == .allowed,
      let promised, real < promised - 61
    {
      let was = before.wasShut ? "was shut" : "was open"
      fault("opened early", "\(Int(promised - real)) s early, \(was), \(status.state)")
      self.promised = nil
    }

    // Nothing was read: there's no book to judge by.
    guard let result, result.book != LockBook() else {
      if !isShut { promised = nil }
      if isShut, let promised, real > max(promised, byDayEnd) + 120 {
        fault("shut past its end, unreadable", "\(Int(real - promised)) s over")
      }
      if isShut, let span = hours, !isFreed(span, phone) {
        fault("shut with no timer to open, unreadable", "\(span.unlock.ISO8601Format())")
      }
      return
    }

    switch status.state {
    case .due: fault("due and not locked", "after \(wake)")
    case .overdue: fault("overdue and not opened", "after \(wake)")
    default: break
    }

    // A lock that began after the last one's end is another lock.
    if isShut, let span = hours, let end = promised,
      real - wall.timeIntervalSince(span.lock) >= end - 61
    {
      promised = nil
    }

    // Never past the unlock time.
    if isShut, let span = hours, wall >= span.unlock {
      fault("shut past the unlock time", "\(span.unlock.ISO8601Format())")
    }
    if isShut, let span = hours, span.unlock.timeIntervalSince(span.lock) > 14 * 3600 {
      fault("over 14 hours", "\(span)")
    }
    if isShut, status.daytime.isEmpty, let promised, real > promised + 61, !clockUnknown {
      fault("shut longer than planned", "\(Int(real - promised)) s over")
    }
    if isShut, let span = hours, !isFreed(span, phone) {
      fault("shut with no timer to open", "nothing for \(span.unlock.ISO8601Format())")
    }

    // Never open for a while without a timer that locks again.
    if case .unlocked(let kind, let again) = status.state, !isShut, kind != .urgent,
      let promised, again.timeIntervalSince(wall) + real < promised - 61,
      !phone.timers.values.contains(where: { $0.timer.starts(at: again, in: phone.calendar) })
    {
      fault("open with nothing to lock again", "until \(again.ISO8601Format())")
    }

    // The lock that isn't doing its job says so.
    if !isShut, !isForAWhile, let span = hours, span.contains(wall), status.state == .open,
      span.unlock.timeIntervalSince(wall) >= 900
    {
      fault("silent: in hours, open, says open", "span \(span)")
    }

    if isShut, let span = hours {
      let end = real + span.unlock.timeIntervalSince(wall)
      promised = min(end, promised.map { $0 > real ? $0 : end } ?? end)
    } else if persons || isSaidBroken || (promised.map { real >= $0 } ?? false) || !isForAWhile {
      promised = nil
    }
  }

  private func isFreed(_ span: Span, _ phone: FakePhone) -> Bool {
    phone.timers.values.contains { $0.timer.frees(span.unlock, in: phone.calendar) }
  }

  /// A fault is only said when there is one.
  private func isSaidRightly(
    _ status: LockStatus, _ phone: FakePhone, _ before: Before, _ ask: LockCommand?
  ) -> Bool {
    switch status.state {
    case .broken(.filesUnusable):
      !phone.canWrite || !before.couldRead
        // Opened with no room to say so, and iPhone won't say whether the way out was used since.
        || (!before.wasShut && before.saidLocked && !phone.isShut())
    case .broken(.timersRefused): before.isRefusing
    case .broken(.accessOff): phone.access != .allowed
    case .broken(.appsGone): done.contains("file") || accessWasOff
    case .notSetUp:
      done.contains("file") || accessWasOff || phone.access != .allowed || Self.isSettingUp(ask)
    default: true
    }
  }
}
