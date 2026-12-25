import Foundation

/// What the lock is going to do. Every page, widget and message makes its words about locking from
/// this, so none can promise a lock that isn't coming or say "locked" when nothing is.
public enum LockOutlook: Equatable, Sendable {
  /// The next lock will come.
  case locks(Span?)
  /// The lock time has passed and nothing has locked.
  case due(Span?)
  /// Chosen apps are shut until the span ends.
  case locked(Span?)
  /// Open for a while. `locksAgain` is nil when they don't lock again, or nothing may promise when.
  /// `Span` is the night they'd be shut for.
  case unlocked(locksAgain: Date?, Span?)
  /// The unlock time has passed and nothing has unlocked yet.
  case overdue(since: Date)
  case wontLock(Why)

  public enum Why: Equatable, Sendable {
    case paused(until: Date?)
    case away
    /// Not tonight. The span is the lock after it.
    case skipped(next: Span?)
    case accessOff, appsGone, timersRefused
    case noApps, noTimes
    /// The lock can't use its own files, so it doesn't know what it would do.
    case cantTell
  }

  /// Whether a lock time may be said as something that will happen, or has.
  public var willLock: Bool {
    switch self {
    case .locks, .due, .locked, .unlocked: true
    case .overdue, .wontLock: false
    }
  }
}

extension LockStatus {
  public var outlook: LockOutlook {
    switch state {
    case .locked, .waiting: .locked(span)
    case .due: .due(span)
    case .unlocked(_, let again):
      // In a lock's last minutes the apps open and it's over: the unlock time locks nothing again.
      .unlocked(
        locksAgain: hasNoTimerToLock || span.map { again >= $0.unlock } == true ? nil : again, span)
    case .overdue(let since): .overdue(since: since)
    case .paused(_, let until): .wontLock(.paused(until: until))
    case .away: .wontLock(.away)
    case .skipped: .wontLock(.skipped(next: span))
    case .broken(let fault): .wontLock(LockOutlook.Why(fault))
    case .notSetUp(.access): .wontLock(.accessOff)
    case .notSetUp(.apps): .wontLock(.noApps)
    case .notSetUp(.times): .wontLock(.noTimes)
    case .open:
      if apps == 0 {
        .wontLock(.noApps)
      } else if span == nil {
        .wontLock(.noTimes)
      } else {
        .locks(span)
      }
    }
  }
}

extension LockOutlook.Why {
  fileprivate init(_ fault: LockState.Fault) {
    self =
      switch fault {
      case .accessOff: .accessOff
      case .appsGone: .appsGone
      case .timersRefused: .timersRefused
      case .filesUnusable: .cantTell
      }
  }
}
