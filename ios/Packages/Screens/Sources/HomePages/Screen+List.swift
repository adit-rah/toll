import Foundation
import Pages
import Promises
import Words

/// "Coming up": what's left of the evening ahead.
extension Screen {
  /// The night the list is about. In the morning the next lock is this evening's, while `tonight`
  /// still holds last night's lines.
  private var listed: [Tonight.Moment] {
    let ahead: Night =
      if let span = now.lock.span {
        Night(containing: span.lock, in: now.calendar)
      } else if now.tonight?.next(after: now.now) != nil {
        now.night
      } else {
        now.night.adding(1, in: now.calendar)
      }
    if let tonight = now.tonight, tonight.night == ahead { return tonight.lines }
    guard let plan = now.plan else { return [] }
    let lines = ahead.isWeekend(in: now.calendar) ? plan.weekend ?? plan.lines : plan.lines
    return lines.compactMap { line in
      guard let time = line.time, let at = ahead.date(at: time, in: now.calendar) else {
        return nil
      }
      return .init(line, at: at, ends: line.ends.flatMap { ahead.date(at: $0, in: now.calendar) })
    }
  }

  mutating func comingUp(without headlined: PlanLineKind? = nil, arranged: Bool = true) {
    let locking = now.lock.outlook.willLock
    let skipped: Set<PlanLineKind> = [.alarm, .goOutside, .unlock, .lock]
    var found: [(at: Date, row: Row)] = listed.compactMap { moment in
      let kind = moment.line.kind
      guard !skipped.contains(kind), kind != headlined,
        kind != .tomorrowsTasks || shows(.tasks),
        locking || (kind != .dimLights && kind != .reminder),
        moment.at > now.now, let name = name(of: kind)
      else { return nil }
      // As they've changed it tonight, not only as the plan has it.
      let changed = kind == .freeTime ? now.freeTime : nil
      let ends = changed?.start == moment.at ? changed?.end : moment.ends
      let until = ends.map { words.until(now.clock($0)) }
      let detail = kind == .reminder ? beforeTheLock(moment.at) : until
      return (moment.at, row(kind.rawValue, at: moment.at, name, detail: detail))
    }
    // The lock's time is the lock's own answer, whatever the plan hoped for.
    if locking, let span = now.lock.span, span.lock > now.now {
      let lock = row(
        PlanLineKind.lock.rawValue, at: span.lock, words.appsLock(now.lock.apps))
      found.append((span.lock, lock))
    }
    if !found.isEmpty {
      parts.append(.heading(shared.comingUp))
      parts.append(.rows(found.sorted { $0.at < $1.at }.map(\.row)))
    }
    if arranged { arrangedParts() }
  }

  /// What the reminder is for, from the lock's own time.
  private func beforeTheLock(_ at: Date) -> Phrase? {
    guard let lock = now.lock.span?.lock else { return nil }
    let minutes = Int((lock.timeIntervalSince(at) / 60).rounded())
    return minutes > 0 ? words.minutesBeforeTheLock(minutes) : nil
  }

  private func row(_ id: String, at: Date, _ name: Phrase, detail: Phrase? = nil) -> Row {
    Row(id, time: Phrase(now.clock(at)), name, detail: detail)
  }

  private func name(of kind: PlanLineKind) -> Phrase? {
    switch kind {
    case .freeTime: shared.freeTime
    case .dimLights: shared.dimTheLights
    case .tomorrowsTasks: shared.writeTomorrowsTasks
    case .reminder: shared.reminder
    case .lastCoffee: shared.lastCoffee
    case .alarm, .goOutside, .unlock, .lock: nil
    }
  }
}
