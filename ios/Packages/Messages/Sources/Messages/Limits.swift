import Foundation
import Promises

/// Showing less when ignored, and the quiet week.
extension History {
  /// Settings lists these as stopped.
  public var stopped: [String] {
    kinds.filter {
      $0.value.ignored >= Numbers.stopsAfterIgnored
        || $0.value.fewer ?? 0 >= Numbers.stopsAfterFewer
    }.keys.sorted()
  }

  /// A Settings switch. Turning one on again also undoes "Send fewer" for what it covers.
  public mutating func turn(_ which: Recipe.OffSwitch, on: Bool) {
    guard on else {
      off.insert(which)
      return
    }
    off.remove(which)
    for recipe in Recipe.all
    where recipe.off == which || (which == .friendNotes && recipe.surfaces.contains(.friend)) {
      kinds[recipe.id]?.fewer = nil
    }
  }

  /// Their switch for it is off. Friends' notes have one of their own besides.
  func hasSwitchedOff(_ recipe: Recipe) -> Bool {
    off.contains(recipe.off) || recipe.surfaces.contains(.friend) && off.contains(.friendNotes)
  }

  /// A friend's note is counted with every other of its kind, whoever sent it.
  static func kind(_ id: String) -> String { String(id.prefix { $0 != "." }) }

  /// Whether this kind may be shown again. Half as often after 5 ignored or one "Send fewer", never
  /// after 10 ignored or a second one.
  func allows(_ id: String, everyDays: Int?, at now: Date, calendar: Calendar) -> Bool {
    guard let kind = kinds[id] else { return true }
    let fewer = kind.fewer ?? 0
    if kind.ignored >= Numbers.stopsAfterIgnored || kind.noes >= 2 { return false }
    if fewer >= Numbers.stopsAfterFewer { return false }
    if let until = kind.noUntil, now < until { return false }
    // With no spacing of its own, it could have come daily.
    guard var every = everyDays ?? (fewer > 0 ? 1 : nil), let last = kind.lastShown else {
      return true
    }
    if kind.ignored >= Numbers.halfAsOftenAfterIgnored { every *= 2 }
    if fewer > 0 { every *= 2 }
    let from = Context.date(of: last, calendar)
    let due = from.adding(every, in: calendar)
    return Context.date(of: now, calendar) >= due
  }

  /// Answered or "Not now": it isn't asked or shown again that day, wherever it was said.
  func holds(_ id: String, at moment: Date, calendar: Calendar) -> Bool {
    // Until a lost day is settled, nothing is said at all.
    if unsettled?.contains(Unsettled.day.rawValue) == true { return true }
    let day = Context.date(of: moment, calendar)
    return [held[id], held[Self.everything]].contains {
      $0.map { Context.date(of: $0, calendar) >= day } ?? false
    }
  }

  public mutating func record(shown id: String, at now: Date) {
    kinds[Self.kind(id), default: .init()].lastShown = now
    kinds[Self.kind(id), default: .init()].shown += 1
  }

  public mutating func record(
    _ answer: MessageAnswer, to id: String, at now: Date, calendar: Calendar
  ) {
    if let last = sent.lastIndex(where: { $0.id == id && $0.at <= now }), answer != .ignored {
      sent[last].answered = true
    }
    var kind = kinds[Self.kind(id), default: .init()]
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
    case .fewer: kind.fewer = (kind.fewer ?? 0) + 1
    }
    kinds[Self.kind(id)] = kind
  }

  /// Counts what went unanswered, starts a quiet week after three in a row, and forgets old lines.
  mutating func settle(at now: Date, calendar: Calendar) {
    forgive(now, calendar: calendar)
    settleLost(at: now, calendar: calendar)
    for line in sent where line.at <= now {
      let id = Self.kind(line.id)
      let last = kinds[id]?.lastShown ?? .distantPast
      if line.at > last { kinds[id, default: .init()].lastShown = line.at }
    }
    let limit = now.addingTimeInterval(-Numbers.answerWithinHours * 3600)
    for index in sent.indices where sent[index].at <= limit && !sent[index].settled {
      sent[index].settled = true
      guard sent[index].asks, !sent[index].answered else { continue }
      record(.ignored, to: sent[index].id, at: now, calendar: calendar)
      let asked = sent.filter { $0.asks && $0.settled }.sorted { $0.at < $1.at }
      let run = asked.reversed().prefix { !$0.answered }.count
      if run > 0, run % Numbers.unansweredBeforeQuiet == 0 {
        // To the end of the seventh day, so next week's one is inside it.
        quietUntil = calendar.date(
          byAdding: .day, value: Numbers.quietDays + 1,
          to: calendar.startOfDay(for: sent[index].at))
      }
    }
    let old = now.addingTimeInterval(-Double(Numbers.forgetDays) * 86_400)
    sent.removeAll { $0.at < old }
    held = held.filter { $0.value >= old }
  }

  /// A clock that was once set far ahead leaves dates in the future. None may keep it quiet for
  /// longer than it would have from now.
  mutating func forgive(_ now: Date, calendar: Calendar) {
    func later(_ days: Int) -> Date { now.addingTimeInterval(Double(days) * 86_400) }
    let slack = later(Numbers.clockSlackDays)
    if let until = quietUntil, until > slack { quietUntil = nil }
    if let until = questionsQuietUntil, until > later(Numbers.questionQuietDays + 1) {
      questionsQuietUntil = nil
    }
    for (id, kind) in kinds {
      if let shown = kind.lastShown, shown > slack { kinds[id]?.lastShown = now }
      if let until = kind.noUntil, until > later(Numbers.noRemovesDays + 1) {
        kinds[id]?.noUntil = later(Numbers.noRemovesDays)
      }
      if let answered = kind.answeredAt, answered > slack { kinds[id]?.answeredAt = nil }
    }
    sent.removeAll { $0.at > slack }
    let latest = Context.date(of: slack, calendar)
    asked = asked.mapValues {
      var one = $0
      one.days = one.days.map { min($0, latest) }
      one.no = one.no.map { min($0, latest) }
      return one
    }
    held = held.filter { $0.value <= slack }
    for index in gifts.indices where gifts[index].at ?? now > slack { gifts[index].at = nil }
    let today = Context.date(of: now, calendar)
    if let shown = self.today?.day, shown > today.adding(1, in: calendar) { self.today = nil }
    if let started, started > today { self.started = today }
    if let yes = askYes, yes > slack { askYes = now }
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

extension History {
  /// The moment, or the first after it that no other message has. Never before now.
  func clear(of moment: Date, from now: Date) -> Date {
    var at = moment
    while sent.contains(where: { abs($0.at.timeIntervalSince(at)) < Numbers.friendApartSeconds }) {
      at += Numbers.friendApartSeconds
    }
    return max(at, now)
  }
}
