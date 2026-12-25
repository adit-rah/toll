import Foundation

/// Gives an ended night its `LockOutcome` from the transition log (#313, D171). The lock is due at
/// its planned start, or when it first could lock after that: the arrival home, or Screen Time
/// access or Dusk coming back. It claims a late or missed lock only when the log shows apps could
/// have locked; otherwise it can't tell.
struct LockRule {
  /// Whether apps could lock after a line, and from when.
  private enum Ready {
    case yes(since: Date, grace: TimeInterval)
    case no
    /// Not known: no line yet, no word of where the phone was, or it was found home with no
    /// arrival to say since when.
    case unclear
  }

  /// The log, oldest first.
  let lines: [Transition]
  let sleep: Block
  /// Locks anywhere: no place on the block, or Dusk without location.
  let anywhere: Bool
  let off: [DuskOff]
  let setup: Date
  let record: LockConfig.Record

  init(
    lines: [Transition], sleep: Block, location: LocationMode, off: [DuskOff], setup: Date,
    record: LockConfig.Record
  ) {
    self.lines = lines
    self.sleep = sleep
    anywhere = sleep.place == nil || location != .places
    self.off = off
    self.setup = setup
    self.record = record
  }

  private var grace: TimeInterval { TimeInterval(record.lateMinutes * 60) }
  private var arrivalGrace: TimeInterval { TimeInterval(record.arrivalMinutes * 60) }

  /// `next` is when the following night's lock was planned: a lock after this night's planned start
  /// and before that is this night's by another time zone's hours (D148).
  func outcome(plannedStart: Date, end: Date, blockStart: Date?, next: Date?) -> LockOutcome {
    if off.covers(plannedStart) { return .notDue }
    if blockStart == nil, !sleep.isOn || plannedStart < setup { return .notDue }
    let start = max(plannedStart, setup)
    if let blockStart, blockStart <= start.addingTimeInterval(grace) { return .onTime }

    let first = index(after: start)
    var ready = before(first, at: start)
    let limit = blockStart ?? end
    for line in lines[first...].prefix(while: { $0.at <= limit }) {
      let now = canLock(line)
      switch (ready, now) {
      case (.yes(let since, let grace), false?):
        if blockStart == nil, line.at.timeIntervalSince(since) > grace {
          // The phone may have left long before Dusk heard of it, unless this line is the leaving.
          return line.home == false && line.cause != .left ? .unknown : .missed
        }
        ready = .no
      case (.yes, _): break
      case (.no, true?), (.unclear, true?):
        ready = came(line, from: ready)
      case (_, false?): ready = .no
      case (_, nil): break
      }
    }
    guard let blockStart else {
      guard !lockedElsewhere(from: plannedStart, next: next) else { return .unknown }
      switch ready {
      case .yes(let since, let grace):
        return end.timeIntervalSince(since) > grace ? .missed : .notDue
      case .no: return .notDue
      case .unclear: return .unknown
      }
    }
    guard case .yes(let since, let grace) = ready else { return .unknown }
    if blockStart.timeIntervalSince(since) <= grace { return .onTime }
    // Changing the night's hours can start its lock at once; the log can't say that from a lock
    // that was late until then. Nor can it for one held by another time zone's hours.
    let locking = lines.first { $0.at == blockStart }
    return locking?.cause == .edit || locking?.heldElsewhere?.contains(sleep.id) == true
      ? .unknown : .late
  }

  /// The first line after `date`; the log can be thousands of lines, and this runs for each night.
  private func index(after date: Date) -> Int {
    var (low, high) = (0, lines.count)
    while low < high {
      let middle = (low + high) / 2
      if lines[middle].at <= date { low = middle + 1 } else { high = middle }
    }
    return low
  }

  /// What held going into the night holds through it: Dusk off, or Screen Time off, logs no line
  /// of its own then (D130). Where the phone was is from the last line that knew.
  private func before(_ index: Int, at start: Date) -> Ready {
    guard let last = lines[..<index].last else { return .unclear }
    guard last.entitled, last.screenTime != false else { return .no }
    if anywhere { return .yes(since: start, grace: grace) }
    switch lines[..<index].last(where: { $0.home != nil })?.home {
    case true?: return .yes(since: start, grace: grace)
    case false?: return .no
    case nil: return .unclear
    }
  }

  private func canLock(_ line: Transition) -> Bool? {
    guard line.entitled, line.screenTime != false else { return false }
    return anywhere ? true : line.home
  }

  /// Apps could lock from this line on: known only when the line says what changed.
  private func came(_ line: Transition, from ready: Ready) -> Ready {
    switch line.cause {
    case .arrived: .yes(since: line.at, grace: arrivalGrace)
    case .permission, .entitlement: .yes(since: line.at, grace: grace)
    default: .unclear
    }
  }

  private func lockedElsewhere(from plannedStart: Date, next: Date?) -> Bool {
    let limit = min(next ?? .distantFuture, plannedStart.addingTimeInterval(24 * 3600))
    return lines[index(after: plannedStart.addingTimeInterval(-1))...]
      .prefix { $0.at < limit }
      .contains { $0.active?.contains(sleep.id) == true }
  }
}
