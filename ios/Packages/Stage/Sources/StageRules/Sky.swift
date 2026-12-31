import Foundation
import Look
import Promises

/// The color words take on a window. The window decides which.
public enum SkyInk: Sendable, Equatable { case light, dark, locked }

/// What the window says about itself, for the page drawn over and under it.
public struct SkyLook: Sendable, Equatable {
  public let ink: SkyInk
  /// The color its land ends in, carried on down under the words. Made by `Palette.ground`, so the
  /// quietest words read on it.
  public let ground: RGB?
  /// The mix of hours its colors are. The page's own come from the same mix. Nil is by the clock.
  public let hour: Hour?
  /// Where the land meets the sky, from the top of the screen.
  public let horizon: Double?
  /// How the hour gets there, while the light moves.
  public let turn: Turn?

  /// The window says when, so the page and its words turn with the sky and never ahead of it. In seconds
  /// after the light began to move.
  public struct Turn: Sendable, Equatable {
    /// When the colors begin to turn, and have.
    public let begins: Double
    public let ends: Double
    /// The ink of the hour it comes from. The new one reads on the sky from `reads` on.
    public let before: SkyInk
    public let reads: Double
    /// Neither reads before then, so no words are shown on the sky.
    public let wordsWait: Bool

    public init(begins: Double, ends: Double, before: SkyInk, reads: Double, wordsWait: Bool) {
      (self.begins, self.ends) = (begins, ends)
      (self.before, self.reads, self.wordsWait) = (before, reads, wordsWait)
    }
  }

  /// The ink that goes with the sky as it is, whether it has `turned` yet or not.
  public func ink(turned: Bool) -> SkyInk { waiting(turned)?.before ?? ink }

  /// The ink of the page's words. Those that wait have the new one from the start: they came in the old
  /// one, and went through the color of the sky on their way to the new.
  public func wordsInk(turned: Bool) -> SkyInk {
    showsWords(turned: turned) ? ink(turned: turned) : ink
  }

  public func showsWords(turned: Bool) -> Bool { waiting(turned)?.wordsWait != true }

  /// The turn whose ink hasn't come yet.
  private func waiting(_ turned: Bool) -> Turn? {
    turned ? nil : turn.flatMap { $0.reads > 0 ? $0 : nil }
  }

  public init(
    _ ink: SkyInk, ground: RGB? = nil, hour: Hour? = nil, horizon: Double? = nil, turn: Turn? = nil
  ) {
    self.turn = turn
    self.ink = ink
    self.ground = ground
    self.hour = hour
    self.horizon = horizon
  }
}

public enum SkySpan {
  /// The night the window is drawn for. It eases out of the night for a while after the unlock, and
  /// only for as long as it's still given that night.
  /// Tonight's own page gets no night when nothing will lock, so no light hangs in its sky. Setting
  /// up keeps it: that's where it's first seen.
  public static func of(_ snapshot: Snapshot, home: Bool = false) -> Span? {
    let ended = snapshot.nights.compactMap(\.planned).first {
      $0.unlock <= snapshot.now
        && snapshot.now < $0.unlock.addingTimeInterval(StageNumbers.wakeMinutes * 60)
    }
    if let ended { return ended }
    // A daytime lock by itself isn't a night.
    let lock = snapshot.lock
    if lock.isOnlyDaytime(usual: snapshot.usual, at: snapshot.now, in: snapshot.calendar) {
      return nil
    }
    return home && !snapshot.lock.willLock ? nil : snapshot.lock.span
  }

  /// The moment a window is shown at when a page asks for an hour. One in the night is that night's:
  /// 3:00 am, looked at in the evening, is still to come.
  public static func moment(_ hour: TimeOfDay, in night: Span?, _ snapshot: Snapshot) -> Date {
    let calendar = snapshot.calendar
    let moments = [0, 1, -1].compactMap { days in
      calendar.date(byAdding: .day, value: days, to: snapshot.now).flatMap {
        calendar.date(bySettingHour: hour.hour, minute: hour.minute, second: 0, of: $0)
      }
    }
    return moments.first { night?.contains($0) == true } ?? moments.first ?? snapshot.now
  }
}

extension LockStatus {
  fileprivate var willLock: Bool {
    switch state {
    case .notSetUp, .broken, .skipped, .paused, .away: false
    case .open, .due, .locked, .overdue, .waiting, .unlocked: true
    }
  }
}
