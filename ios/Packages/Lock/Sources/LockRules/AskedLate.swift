import Foundation
import Promises

/// A command can get its turn long after the tap: another program was at the lock, or iPhone suspended the
/// app in between. What someone set always counts. What was meant for that moment doesn't, once the moment
/// is over: "Lock apps now" from last night locks nothing in the morning.
extension LockRun {
  /// When it was asked, and never later than now: the clock may have been set back since.
  func whenAsked(by now: Date) -> Date { asked.map { min($0, now) } ?? now }

  func isPast(_ command: LockCommand, _ read: LockRead, at now: Date) -> Bool {
    let asked = whenAsked(by: now)
    let late = now.timeIntervalSince(asked)
    // The app didn't wait for this and opened apps itself, and that has been seen and is over.
    if command == .unlock(.urgent), read.known?.hasHad(tappedAt: asked) == true { return true }
    guard late > LockNumbers.atOnce else { return false }
    var isTurned: Bool { read.known?.hasTurned(from: asked, to: now, in: calendar) ?? false }
    switch command {
    case .choose, .refresh, .setUsual, .setRules, .saveDaytime, .deleteDaytime, .savePlace,
      .deletePlace, .deleteEverything, .pause, .resume:
      return false
    // Whoever needs their apps has them for as long as they were promised, whatever began meanwhile.
    case .unlock(.urgent): return late >= LockNumbers.unlocked
    case .unlockForHelp: return late >= LockNumbers.help
    case .unlock(.fiveMinutes): return late >= LockNumbers.wait + LockNumbers.unlocked || isTurned
    // It has seconds of its own, from when apps were locked.
    case .undo: return late >= 86_400
    // They may well be up before this is heard. It's about the last night, and never the next one.
    case .imUp:
      return read.known?.hasTurned(from: asked, to: now, in: calendar, begins: true) ?? false
    case .lockNow, .endEarlyLock, .lockLater, .turnIn, .tonight, .skipTonight, .useUsualTonight,
      .keepLocked, .lockAgain, .skipDaytimeToday, .unskipDaytime:
      return isTurned
    }
  }
}

extension LockBook {
  /// The bare way out was used at this very tap, and nothing is open any more. Both go by when it was.
  func hasHad(tappedAt tap: Date) -> Bool {
    unlock?.isOpen != true && wayOuts.contains(Self.endOfWayOut(tappedAt: tap))
  }

  /// Whether a lock's own time to begin came since, or to end. One made by hand began because somebody
  /// said so, and what they said next is about it.
  func hasTurned(from then: Date, to now: Date, in calendar: Calendar, begins: Bool = false) -> Bool
  {
    if now.timeIntervalSince(then) >= 86_400 { return true }
    var spans = daytimeOn.map(\.span)
    for moment in [then, now] {
      let night = Night(containing: moment, in: calendar)
      spans += (-1...1).compactMap { plannedSpan(night.adding($0, in: calendar), in: calendar) }
      spans += daytime.flatMap { self.spans(of: $0, at: moment, in: calendar) }
    }
    if let night { spans.append(night.span) }
    let byHand = tonight.flatMap { $0.why == .byHand ? $0.span.lock : nil }
    return spans.flatMap { begins ? [$0.lock] : [$0.lock, $0.unlock] }.contains {
      $0 > then && $0 <= now && $0 != byHand
    }
  }
}
