import Foundation

/// The widget's timeline: the line now, then each time it changes, worked out ahead from the
/// saved state by the same reconcile every process runs, so the times come from the hours, the
/// pause and the free nights as Dusk keeps them and nothing has to wake the widget to change it.
/// Where the phone is can't be known ahead: the line keeps the last place iOS reported, and the
/// app hands the widget a new timeline when that changes; the monitor asks for one at every wake
/// it gets, which covers a change of time zone and an edit applied at the night's end.
public struct LockScreenTimeline: Equatable, Sendable {
  /// The widget's kind: the app and the monitor ask iOS to reload it by this name, and the widget
  /// extension declares it. Renaming it strands widgets people have placed.
  public static let widgetKind = "com.advan.toll.tonight"

  public struct Entry: Equatable, Sendable {
    public var date: Date
    public var line: LockScreenLine
  }

  public var entries: [Entry]
  /// When iOS should ask for the next timeline.
  public var reloadAt: Date

  public init(
    _ state: DuskState?, now: Date, calendar: Calendar, config: TollConfig = .defaults
  ) {
    let settings = config.lockScreen
    guard var state else {
      entries = [Entry(date: now, line: .unread)]
      reloadAt = now.addingTimeInterval(TimeInterval(settings.retryMinutes * 60))
      return
    }
    let horizon = now.addingTimeInterval(TimeInterval(settings.horizonHours * 3600))
    var entries: [Entry] = []
    var at = now
    // Where it stops looking: past the last change it worked out, iOS asks again from there.
    var reload: Date?
    // Twice the entries: a step at midnight, or a change Tonight doesn't show, adds no line.
    for _ in 0..<(settings.maxEntries * 2) where reload == nil {
      // The wall clock, with no anchor: ahead of time there is no boot to anchor to (D12).
      Engine.reconcile(
        &state, wall: at, monotonic: nil, calendar: calendar, cause: .foreground, config: config)
      let line = LockScreenLine(state, now: at, calendar: calendar, config: config)
      if entries.last?.line != line {
        guard entries.count < settings.maxEntries else {
          reload = at
          continue
        }
        entries.append(Entry(date: at, line: line))
      }
      guard let next = Self.nextChange(state, after: at, calendar: calendar), next < horizon
      else {
        reload = horizon
        continue
      }
      at = next
    }
    self.entries = entries
    reloadAt = max(
      reload ?? at, now.addingTimeInterval(TimeInterval(settings.retryMinutes * 60)))
  }

  /// What the widget would show and when, as text the app keeps between launches: iOS needs a
  /// new timeline only when this differs from the one it was last handed. The first line's time
  /// is always now, so only its glyph and words count.
  public var signature: String {
    entries.enumerated().map { index, entry in
      let line = entry.line
      let at = index == 0 ? "" : String(Int(entry.date.timeIntervalSince1970))
      return [at, line.glyph.rawValue, line.text, line.other ?? ""].joined(separator: "\u{1F}")
    }.joined(separator: "\n")
  }

  /// The next moment the line could change: a block starting or ending, the pause's wait or
  /// minutes ending, a turn off ending, or midnight, when "tomorrow" becomes "tonight".
  static func nextChange(_ state: DuskState, after now: Date, calendar: Calendar) -> Date? {
    var times: [Date] = Array(state.runtime.active.values)
    for block in state.lockBlocks where block.isOn {
      if let start = block.schedule.nextStart(after: now, calendar: calendar) {
        times.append(start)
      }
      if let night = block.schedule.occurrence(containing: now, calendar: calendar) {
        times.append(night.end)
      }
    }
    if let door = state.door {
      times.append(door.waitEndsAt)
      if let expires = door.expiresAt { times.append(expires) }
    }
    if let until = state.off(at: now)?.until { times.append(until) }
    if let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) {
      times.append(midnight)
    }
    return times.filter { $0 > now }.min()
  }
}
