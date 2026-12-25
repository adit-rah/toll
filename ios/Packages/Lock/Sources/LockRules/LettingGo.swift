import Foundation
import Promises

extension LockCommand {
  /// Every other command leaves apps open when the hours of a lock have begun: whatever someone sets
  /// right in the middle of the night never locks their apps on the spot.
  var mayLockAtOnce: Bool {
    switch self {
    case .lockNow, .resume, .useUsualTonight, .unskipDaytime: true
    default: false
    }
  }
}

/// A lock whose hours have begun without it isn't joined. Its first start is the next one.
extension LockBook {
  /// The locks whose hours have begun, and that aren't on. Nil is the night. True for one that the next
  /// look would start: nothing keeps it away, such as its apps or where they are.
  func begunWithout(at now: Date, in calendar: Calendar) -> [UUID?: Bool] {
    var all: [UUID?: Bool] = [:]
    if night == nil, let due = due(at: now, in: calendar) {
      let ignoresPlace = tonight?.night == due.night && tonight?.why == .byHand
      all[nil] = canLock && (ignoresPlace || !isAwayTonight(at: now))
    }
    for lock in daytime where !isOn(lock.id) && due(lock, at: now, in: calendar) != nil {
      all[lock.id] = canLock(lock.id) && !isAway(from: lock.place, at: now)
    }
    return all
  }

  /// Whatever was changed, what would start because of it is let go. `before` is from before the
  /// change. A lock that's on isn't touched.
  mutating func letGo(
    ofWhatBeganSince before: [UUID?: Bool], at now: Date, in calendar: Calendar,
    wasSkipped: Night? = nil
  ) {
    for (id, starts) in begunWithout(at: now, in: calendar) where before[id] != starts {
      // It was away already, and still is.
      if before[id] != nil, !starts { continue }
      if let id {
        letGoOfDaytime(id, at: now, in: calendar)
      } else if let due = due(at: now, in: calendar) {
        letGo(due, at: now, because: wasSkipped == due.night)
      }
    }
  }

  mutating func letGo(_ due: Due, at now: Date, because isSkipped: Bool = false) {
    guard night == nil, due.span.lock < now else { return }
    ended = Ended(night: due.night, at: now)
    if note?.night != due.night { note = NightNote(night: due.night, planned: due.span) }
    // Something kept it from locking before this, and that's what there is to tell.
    if note?.blocked != true, note?.whyNotDue != .notAtHome {
      note?.whyNotDue = isSkipped ? .skipped : .notSetUp
    }
  }

  private mutating func letGoOfDaytime(_ id: UUID, at now: Date, in calendar: Calendar) {
    guard !isOn(id), let lock = daytime.first(where: { $0.id == id }),
      let span = due(lock, at: now, in: calendar), span.lock < now
    else { return }
    skippedToday.append(SkippedToday(id: id, until: now))
  }

  /// The first moment there's something to lock, and iPhone lets it.
  mutating func letGoOfEverything(at now: Date, in calendar: Calendar) {
    letGo(ofWhatBeganSince: [:], at: now, in: calendar)
  }
}
