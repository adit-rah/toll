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
  private var setSince = false
  private var restartedSince = false
  /// What this phone has done to the lock so far, so a fault says what it takes to happen.
  private var done: Set<String> = []

  mutating func step(_ what: String) {
    told.append(what)
    if told.count > 16 { told.removeFirst() }
  }
  mutating func clockSet() {
    setSince = true
    done.insert("clock")
  }
  mutating func did(_ what: String) { done.insert(what) }
  mutating func restarted() { restartedSince = true }
  mutating func lostTheFile() {
    done.insert("file")
    promised = nil
  }
  mutating func accessChanged() { promised = nil }

  private mutating func fault(_ kind: String, _ what: String) {
    let kind = done.isEmpty ? kind : "\(kind) [after \(done.sorted().joined(separator: "+"))]"
    guard met.insert(kind).inserted else { return }
    faults.append(RealFault(kind: kind, what: what, steps: told))
  }

  mutating func judge(
    _ phone: FakePhone, _ result: LockResult?, _ ask: LockCommand?, shutBefore: Bool,
    wake: LockWake,
    real: Double, wall: Date
  ) {
    let isShut = phone.isShut()
    // "It's urgent" and "I'm up" always work. Too early to be up is the one "no" there is.
    if isShut, ask == .unlock(.urgent) || ask == .imUp {
      var tooEarly = false
      if case .refused(.tooEarly, _) = result?.answer { tooEarly = true }
      if !tooEarly { fault("urgent or I'm up left apps shut", "\(phone.saved)") }
    }
    // What a page shows, and what a widget would read by itself.
    let widget = LockRun(phone, in: phone.calendar).status(at: wall)
    let status = result?.answer?.status ?? widget
    for one in [status, widget] where one.isLocked != isShut {
      fault("says one thing and does another", "says \(one.state), phone \(phone.shield)")
    }
    // Nothing was read: there's no book to judge by.
    guard let result, result.book != LockBook() else {
      if !isShut {
        if let promised, real < promised - 61, ask != .unlock(.urgent), ask != .imUp {
          fault("opened early, unreadable", "\(wake)")
        }
        promised = nil
      }
      if isShut, let promised, real > promised + 120 {
        fault("shut past its end, unreadable", "\(Int(real - promised)) s over")
      }
      return
    }
    let book = result.book
    let clockUnknown = setSince && restartedSince
    (setSince, restartedSince) = (false, false)

    switch status.state {
    case .due: fault("due and not locked", "after \(wake)")
    case .overdue: fault("overdue and not opened", "after \(wake)")
    default: break
    }

    // A lock that began after the last one's end is another lock.
    if isShut, let span = status.span, let end = promised,
      real - wall.timeIntervalSince(span.lock) >= end - 61
    {
      promised = nil
    }

    // Never past the unlock time.
    if isShut, let span = status.span, wall >= span.unlock {
      fault("shut past the unlock time", "\(span.unlock.ISO8601Format())")
    }
    if isShut, let span = status.span, span.unlock.timeIntervalSince(span.lock) > 14 * 3600 {
      fault("over 14 hours", "\(span)")
    }
    if isShut, let promised, real > promised + 61, !clockUnknown {
      fault("shut longer than planned", "\(Int(real - promised)) s over")
    }
    if isShut, let span = status.span,
      !phone.timers.values.contains(where: {
        $0.timer.frees(span.unlock, in: phone.calendar)
      })
    {
      fault("shut with no timer to open", "nothing for \(span.unlock.ISO8601Format())")
    }

    // Never opened early, and never without a timer that locks again.
    var refused = false
    if case .refused = result.answer { refused = true }
    let persons: Bool =
      switch ask {
      case .imUp, .unlock(.urgent): true
      case .undo, .deleteEverything, .endEarlyLock: !refused
      default: false
      }
    if case .unlocked(let kind, let again) = status.state, !isShut, kind != .urgent,
      let promised, again.timeIntervalSince(wall) + real < promised - 61,
      !phone.timers.values.contains(where: { $0.timer.starts(at: again, in: phone.calendar) })
    {
      fault("open with nothing to lock again", "until \(again.ISO8601Format())")
    }
    var isForAWhile = book.unlock?.isOpen == true
    if case .unlocked = status.state { isForAWhile = true }
    // After a lost file nothing knows what to lock until apps are chosen again.
    let isVoid = done.contains("file") && status.state == .broken(.appsGone)
    if !isShut, !isForAWhile, !persons, !isVoid, !clockUnknown, phone.access == .allowed,
      let promised, real < promised - 61,
      !book.timers.refused.contains(where: { $0.hasPrefix("end.") })
    {
      fault(
        "opened early",
        "\(Int(promised - real)) s early, \(shutBefore ? "was shut" : "was open"), \(status.state)")
      self.promised = nil
    }

    // The lock that isn't doing its job says so.
    if !isShut, !isForAWhile, let span = status.span, span.contains(wall), status.state == .open,
      span.unlock.timeIntervalSince(wall) >= 900
    {
      fault("silent: in hours, open, says open", "span \(span)")
    }

    if isShut, let span = status.span {
      let end = real + span.unlock.timeIntervalSince(wall)
      promised = min(end, promised.map { $0 > real ? $0 : end } ?? end)
    } else if persons || (promised.map { real >= $0 } ?? false) || !isForAWhile {
      promised = nil
    }
  }
}
