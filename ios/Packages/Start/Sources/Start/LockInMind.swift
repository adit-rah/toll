import Foundation
import Promises

/// The lock as its own rules say it would be, worked out in memory: no file is opened and nothing is
/// asked of iPhone.
public protocol LockInMind: Sendable {
  func status(at now: Date) -> LockStatus
  var notes: LockNotes { get }
  /// What the lock would answer, and the lock after it.
  func after(_ command: LockCommand, at now: Date) -> (lock: any LockInMind, answer: LockAnswer)?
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

  /// It's about the night or the day it was asked on, and means nothing after it.
  var isAboutTonight: Bool {
    switch self {
    case .lockLater, .turnIn, .tonight, .skipTonight, .useUsualTonight, .skipDaytimeToday,
      .unskipDaytime:
      true
    default: false
    }
  }
}

/// What was asked of the lock and isn't done yet, as it's kept until it is.
public struct LockAsked: Codable, Sendable, Equatable {
  public struct One: Codable, Sendable, Equatable {
    public var command: LockCommand
    public var at: Date
    public init(_ command: LockCommand, at: Date) { (self.command, self.at) = (command, at) }
  }
  public var all: [One]
  public init(_ all: [One] = []) { self.all = all }

  /// What still means something, for an app that opens again.
  func due(at now: Date, in calendar: Calendar) -> [LockCommand] {
    all.filter {
      !$0.command.isAboutTonight
        || Night(containing: $0.at, in: calendar) == Night(containing: now, in: calendar)
    }.map(\.command)
  }
}
