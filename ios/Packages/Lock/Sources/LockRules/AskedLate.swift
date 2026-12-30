import Foundation
import Promises

/// A command can get its turn long after the tap: another program was at the lock, or iPhone suspended the
/// app in between. Then what was meant for that moment may be over. `asked` is now without the time it
/// really waited, so setting the clock makes nothing late.
extension LockRun {
  func whenAsked(by now: Date) -> Date { asked.map { min($0, now) } ?? now }

  func isPast(_ command: LockCommand, _ read: LockRead, at now: Date) -> Bool {
    let asked = whenAsked(by: now)
    let waited = now.timeIntervalSince(asked)
    guard waited >= LockNumbers.soon else { return false }
    switch command {
    case .choose, .refresh, .setUsual, .setRules, .saveDaytime, .deleteDaytime, .savePlace,
      .deletePlace, .deleteEverything, .pause, .resume:
      return false
    // They name the lock they're about.
    case .undo, .endEarlyLock: return false
    case .unlock(.urgent): return waited >= LockNumbers.unlocked
    case .unlock(.fiveMinutes): return waited >= LockNumbers.wait + LockNumbers.unlocked
    case .unlockForHelp: return waited >= LockNumbers.help
    // Nobody is locked in by a tap they've forgotten.
    case .lockNow, .lockAgain: return waited > LockNumbers.remembered
    case .imUp: return read.known?.night.map { $0.span.lock > asked } ?? false
    // Hours may be for a later night than the one that was ahead.
    case .tonight(let span): return span.unlock > asked && span.unlock <= now
    case .lockLater, .turnIn, .skipTonight, .useUsualTonight, .keepLocked:
      return read.known?.isEveningOver(asked: asked, at: now, in: calendar) ?? false
    case .skipDaytimeToday(let id), .unskipDaytime(let id):
      return read.known?.isDaytimeOver(id, asked: asked, at: now, in: calendar) ?? false
    }
  }
}

extension LockBook {
  /// Of two taps about the same thing the later one counts, whatever the order they're heard in. Now and
  /// then iPhone puts its clock right by a few seconds, and that puts no tap before another.
  func isSince(_ asked: Date, _ tapped: Date) -> Bool { tapped > asked + LockNumbers.putRight }

  /// The bare way out was used at this very tap, and nothing is open any more. Both go by when it was.
  func hasHad(tappedAt tap: Date) -> Bool {
    unlock?.isOpen != true && wayOuts.contains(Self.endOfWayOut(tappedAt: tap))
  }

  /// The lock that's on was there when they asked, or asked for by then. One made by hand has the time of
  /// its tap, which is how what's said about it later knows it from another.
  func wasLocked(at asked: Date) -> Bool {
    guard let on = night else { return false }
    let byHand = tonight.flatMap { $0.night == on.night && $0.why == .byHand ? $0.at : nil }
    return !isSince(asked, byHand ?? on.since)
  }

  /// Whether the evening that was ahead when they asked, or going on, has ended.
  func isEveningOver(asked: Date, at now: Date, in calendar: Calendar) -> Bool {
    let night = Night(containing: asked, in: calendar)
    let evening = (-1...9).lazy.map { night.adding($0, in: calendar) }
      .compactMap { night in
        self.plannedSpan(night, in: calendar).map { Due(night: night, span: $0) }
      }
      .first { $0.span.unlock > asked && !self.hasEnded($0.night, by: asked) }
    guard let evening else { return Night(containing: now, in: calendar) != night }
    return evening.span.unlock <= now || hasEnded(evening.night, by: now)
  }
  private func hasEnded(_ night: Night, by date: Date) -> Bool {
    ended.map { $0.night == night && $0.at <= date } ?? false
  }

  func isDaytimeOver(_ id: UUID, asked: Date, at now: Date, in calendar: Calendar) -> Bool {
    daytime.first { $0.id == id }
      .flatMap { spans(of: $0, at: asked, in: calendar).first { $0.unlock > asked } }
      .map { $0.unlock <= now } ?? false
  }
}
