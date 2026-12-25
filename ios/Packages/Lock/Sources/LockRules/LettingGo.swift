import Foundation
import Promises

extension LockCommand {
  /// Every other command leaves apps open when the hours of a lock have begun: setting up, new times or
  /// a skip never lock anyone's apps on the spot.
  var mayLockAtOnce: Bool {
    switch self {
    case .lockNow, .resume, .useUsualTonight: true
    default: false
    }
  }
}

/// A lock whose hours have begun without it isn't joined. Its first start is the next one.
extension LockBook {
  mutating func letGo(_ due: Due, at now: Date, because isSkipped: Bool = false) {
    guard night == nil, due.span.lock < now else { return }
    ended = Ended(night: due.night, at: now)
    if note?.night != due.night { note = NightNote(night: due.night, planned: due.span) }
    // Something kept it from locking before this, and that's what there is to tell.
    if note?.blocked != true { note?.whyNotDue = isSkipped ? .skipped : .notSetUp }
  }

  mutating func letGoOfDaytime(_ id: UUID, at now: Date, in calendar: Calendar) {
    guard !isOn(id), let lock = daytime.first(where: { $0.id == id }),
      let span = due(lock, at: now, in: calendar), span.lock < now
    else { return }
    skippedToday.append(SkippedToday(id: id, until: now))
  }

  /// The first moment there's something to lock, and iPhone lets it.
  mutating func letGoOfEverything(at now: Date, in calendar: Calendar) {
    if let due = due(at: now, in: calendar) { letGo(due, at: now) }
    for lock in daytime where ownApps(of: lock.id) == nil {
      letGoOfDaytime(lock.id, at: now, in: calendar)
    }
  }
}
