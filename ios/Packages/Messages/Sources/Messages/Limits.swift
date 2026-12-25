import Foundation
import Promises

/// Showing less when ignored, and the quiet week.
extension History {
  /// Settings lists these as stopped.
  public var stopped: [String] {
    kinds.filter { $0.value.ignored >= Numbers.stopsAfterIgnored }.keys.sorted()
  }

  /// Whether this kind may be shown again. Half as often after 5 ignored, never after 10.
  func allows(_ id: String, everyDays: Int?, at now: Date, calendar: Calendar) -> Bool {
    guard let kind = kinds[id] else { return true }
    if kind.ignored >= Numbers.stopsAfterIgnored || kind.noes >= 2 { return false }
    if let until = kind.noUntil, now < until { return false }
    guard var every = everyDays, let last = kind.lastShown else { return true }
    if kind.ignored >= Numbers.halfAsOftenAfterIgnored { every *= 2 }
    let from = Context.date(of: last, calendar)
    let due = from.adding(every, in: calendar)
    return Context.date(of: now, calendar) >= due
  }

  public mutating func record(shown id: String, at now: Date) {
    kinds[id, default: .init()].lastShown = now
    kinds[id, default: .init()].shown += 1
  }

  public mutating func record(
    _ answer: MessageAnswer, to id: String, at now: Date, calendar: Calendar
  ) {
    if let last = sent.lastIndex(where: { $0.id == id && $0.at <= now }), answer != .ignored {
      sent[last].answered = true
    }
    var kind = kinds[id, default: .init()]
    if answer != .ignored { kind.answeredAt = now }
    switch answer {
    case .yes:
      kind.done += 1
      kind.ignored = 0
    case .notNow: kind.ignored = 0
    case .no:
      kind.noes += 1
      kind.noUntil = calendar.date(byAdding: .day, value: Numbers.noRemovesDays, to: now)
    case .ignored: kind.ignored += 1
    }
    kinds[id] = kind
  }

  /// Counts what went unanswered, starts a quiet week after three in a row, and forgets old lines.
  mutating func settle(at now: Date, calendar: Calendar) {
    for line in sent where line.at <= now {
      let last = kinds[line.id]?.lastShown ?? .distantPast
      if line.at > last { kinds[line.id, default: .init()].lastShown = line.at }
    }
    let limit = now.addingTimeInterval(-Numbers.answerWithinHours * 3600)
    for index in sent.indices where sent[index].at <= limit && !sent[index].settled {
      sent[index].settled = true
      guard sent[index].asks, !sent[index].answered else { continue }
      record(.ignored, to: sent[index].id, at: now, calendar: calendar)
      let asked = sent.filter { $0.asks && $0.settled }.sorted { $0.at < $1.at }
      let run = asked.reversed().prefix { !$0.answered }.count
      if run > 0, run % Numbers.unansweredBeforeQuiet == 0 {
        quietUntil = calendar.date(byAdding: .day, value: Numbers.quietDays, to: sent[index].at)
      }
    }
    let old = now.addingTimeInterval(-Double(Numbers.forgetDays) * 86_400)
    sent.removeAll { $0.at < old }
  }

  /// Whether one more counted notification fits at that moment.
  func hasRoom(for slot: Recipe.Slot, id: String, at: Date, calendar: Calendar) -> Bool {
    switch slot {
    case .uncounted: return true
    case .friend:
      let evening = Night(containing: at, in: calendar)
      let these = sent.filter {
        // Most are days away, which is cheaper to see than their evening.
        $0.slot == .friend && abs($0.at.timeIntervalSince(at)) < 2 * 86_400
          && Night(containing: $0.at, in: calendar) == evening
      }
      return these.count < Numbers.friendsAnEvening
        && !(id.hasPrefix("go-to-bed.") && these.contains { $0.id == id })
    case .day, .night:
      return !sent.contains {
        let apart = abs($0.at.timeIntervalSince(at))
        guard $0.slot == slot, apart < 2 * 86_400 else { return false }
        if apart < Numbers.slotGapHours * 3600 { return true }
        return slot == .day
          ? Context.date(of: $0.at, calendar) == Context.date(of: at, calendar)
          : Night(containing: $0.at, in: calendar) == Night(containing: at, in: calendar)
      }
    }
  }
}
