import Foundation
import Promises

/// The old lock's apps, times, places and unlocks left, and the lock that's on with the end it was
/// given. The same file always gives the same lock, so nothing is lost if saving it fails: the next
/// look starts from the old file again.
extension LockBook {
  public init(_ old: OldLock, at now: Date, in calendar: Calendar) {
    self.init()
    guard let night = old.night else { return }
    let today = Night(containing: now, in: calendar)
    usual = old.hours(of: night)
    rules = old.rules(of: night)
    apps = night.apps
    places = old.places
    seen = old.seen
    setUpAt = old.setUpAt
    access = old.isAllowed.map { $0 ? .allowed : .off } ?? .notAsked
    clock = old.clock
    recorded = today.adding(-1, in: calendar)
    for block in old.blocks where !block.isNight {
      for lock in old.daytime(block) {
        daytime.append(lock)
        daytimeApps.append(AppsOf(id: lock.id, apps: block.apps))
      }
    }
    turnOffTooMany(at: now, in: calendar)
    for (id, edit) in old.later.sorted(by: { $0.key < $1.key }) {
      take(edit, for: id, from: old)
    }

    for block in old.blocks {
      if let end = old.on[block.id], end > now { goOn(block, until: end, at: now, in: calendar) }
      guard let end = old.ended[block.id], end <= now else { continue }
      if block.isNight {
        ended = Ended(night: Night(containing: end - 1, in: calendar), at: end)
      } else {
        skippedToday += old.daytime(block).map { SkippedToday(id: $0.id, until: end) }
      }
    }
    take(old.unlock, night: night.id, at: now)
    if let off = old.off, !isAnythingOn {
      pause = Pause(why: .chosen, from: off.since, until: off.until, at: off.since)
    }
    // They said so. Everything they chose is still here, and one tap starts it again.
    if old.wasEnded {
      self.night = nil
      daytimeOn = []
      unlock = nil
      pause = Pause(why: .chosen, from: now, until: nil, at: now)
    }

    // Its week began at noon on that day too, and was saved as midnight.
    let began = old.week.map { [$0 + 43_200] } ?? []
    let used = thisWeek(began, at: now, in: calendar).isEmpty ? 0 : old.used
    let open = unlock.flatMap { $0.isOpen && $0.isCounted ? $0.opens : nil }
    if used > 0 { counted = [open ?? now] + Array(repeating: now, count: used - 1) }
  }

  /// A lock that's on keeps its end. Its start is when its hours began.
  private mutating func goOn(
    _ block: OldLock.Block, until end: Date, at now: Date, in calendar: Calendar
  ) {
    if block.isNight {
      let night = [Night(containing: end - 1, in: calendar)].flatMap {
        [$0, $0.adding(-1, in: calendar)]
      }
      let spans = night.map { ($0, usualSpan($0, in: calendar)) }
      let own =
        (spans.first { $0.1?.unlock == end } ?? spans.first { $0.1?.contains(now) == true })?.0
      let on = own ?? Night(containing: min(now, end - 1), in: calendar)
      let lock = own.flatMap { usualSpan($0, in: calendar)?.lock } ?? now
      let span = Span(lock: min(max(lock, end - LockNumbers.longest), now), unlock: end)
      self.night = NightOn(night: on, span: span, since: span.lock)
      note = NightNote(night: on, planned: span, lockedAt: span.lock, start: .cantTell)
    } else if let lock = daytime.first(where: { $0.id == UUID(old: block.id) }) {
      let from = due(lock, at: now, in: calendar)?.lock ?? now
      daytimeOn.append(DaytimeLockOn(id: lock.id, span: Span(lock: from, unlock: end)))
    }
  }

  /// An unlock under way goes on, and locks again when it said. One for a single block of two that
  /// are on doesn't: here it would open both.
  private mutating func take(_ old: OldLock.Unlock?, night id: String, at now: Date) {
    guard let old, isAnythingOn, locksOn == 1 || old.block == nil else { return }
    let ends = old.ends ?? old.opens + LockNumbers.unlocked
    guard ends > now, ends <= now + 2100 else { return }
    let name = "\(Int(old.opens.timeIntervalSince1970))"
    unlock = Unlock(
      id: UUID(old: name), kind: .fiveMinutes, opens: old.opened ?? old.opens, locksAgain: ends,
      isOpen: old.opened != nil,
      isCounted: old.opened != nil && old.block.map { $0 == id } ?? true)
  }

  private mutating func take(_ edit: OldLock.Block?, for id: String, from old: OldLock) {
    guard let before = old.blocks.first(where: { $0.id == id }) else { return }
    if before.isNight {
      guard let edit else { return }
      if let hours = old.hours(of: edit), hours != usual { later.append(.setUsual(hours)) }
      if old.rules(of: edit) != rules { later.append(.setRules(old.rules(of: edit))) }
      if edit.apps != apps { laterApps.append(AppsOf(id: nil, apps: edit.apps)) }
      return
    }
    let new = edit.map { old.daytime($0) } ?? []
    let gone = old.daytime(before).filter { lock in !new.contains { $0.id == lock.id } }
    later += gone.map { .deleteDaytime($0.id) } + new.map { .saveDaytime($0) }
    if let edit { laterApps += new.map { AppsOf(id: $0.id, apps: edit.apps) } }
  }

  /// The old lock took 8 kinds of hours, and there's room for 3 beside the night. The rest are kept,
  /// turned off.
  private mutating func turnOffTooMany(at now: Date, in calendar: Calendar) {
    var hours: [DaytimeLock.Hours] = []
    for index in daytime.indices where daytime[index].on {
      if hours.contains(daytime[index].hours) { continue }
      if hours.count < LockNumbers.daytimePatterns {
        hours.append(daytime[index].hours)
      } else {
        daytime[index].on = false
      }
    }
  }
}

extension OldLock {
  func hours(of night: Block) -> UsualHours? {
    var usual = UsualHours(byWeekday: [:])
    for hours in night.hours {
      let long = Int(LockNumbers.longest / 60)
      let sleep = (hours.to.minutes - hours.from.minutes + 1440) % 1440
      let lead = max(0, min(before, long - sleep))
      let trail = max(0, min(after, long - sleep - lead))
      let to = hours.from.adding(min(sleep, long) + trail)
      for day in hours.weekdays {
        usual.byWeekday[day] = .init(lock: hours.from.adding(-lead), unlock: to)
      }
    }
    return usual.byWeekday.isEmpty ? nil : usual
  }

  func rules(of night: Block) -> NightRules {
    NightRules(unlocksAWeek: night.unlocksAWeek, onlyAtHome: night.place != nil)
  }

  /// One for each kind of hours it had.
  func daytime(_ block: Block) -> [DaytimeLock] {
    block.hours.enumerated().map { index, hours in
      DaytimeLock(
        id: UUID(old: index == 0 ? block.id : "\(block.id) \(index)"), name: block.name,
        weekdays: hours.weekdays, from: hours.from, to: hours.to,
        place: block.place.map { UUID(old: $0) }, on: block.isOn)
    }
  }
}
