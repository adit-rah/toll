import Foundation
import Promises

/// The lock as its own rules say it would be, worked out in memory: no file is opened and nothing is
/// asked of iPhone.
public protocol LockInMind: Sendable {
  func status(at now: Date) -> LockStatus
  var notes: LockNotes { get }
  /// What the lock would answer, and the lock after it.
  /// `asked` is when it was tapped: what was meant for that moment is refused once the moment is over.
  func after(_ command: LockCommand, at now: Date, asked: Date) -> (
    lock: any LockInMind, answer: LockAnswer
  )?
  /// The lock after it has only looked at the clock.
  func looked(at now: Date) -> (any LockInMind)?
  /// Whether nothing at all sets them apart.
  func isSame(as other: any LockInMind) -> Bool
}

extension LockCommand {
  /// What someone sets for later. The lock can do it behind them, because nothing is shut or opened by
  /// it now. Everything else is waited for: until the lock has said so, no page says that apps are locked,
  /// or open.
  var canFollow: Bool {
    switch self {
    case .choose, .refresh, .lockLater, .turnIn, .tonight, .skipTonight, .useUsualTonight, .pause,
      .resume, .setUsual, .setRules, .saveDaytime, .skipDaytimeToday, .unskipDaytime,
      .deleteDaytime,
      .savePlace, .deletePlace:
      true
    case .lockNow, .undo, .endEarlyLock, .unlock, .unlockForHelp, .keepLocked, .lockAgain, .imUp,
      .deleteEverything:
      false
    }
  }

  /// Whoever asks for apps to open, or says they're up, waits for nothing that was asked before.
  var goesFirst: Bool {
    switch self {
    case .unlock, .unlockForHelp, .imUp: true
    default: false
    }
  }
}

extension LockInMind {
  func after(_ command: LockCommand, at now: Date) -> (lock: any LockInMind, answer: LockAnswer)? {
    after(command, at: now, asked: now)
  }
  /// Whether nothing but the time sets it apart from the other.
  func isJust(_ other: any LockInMind, at now: Date) -> Bool {
    other.looked(at: now).map(isSame(as:)) ?? false
  }
}
