import Foundation

/// The Lock Screen widget's line (D159): what Tonight's state says, in one line, so the two never
/// differ. "Apps lock at 10:00 pm", "Apps open at 7:15 am", "Paused until 11:51 pm", and the
/// other states as Tonight names them.
public struct LockScreenLine: Equatable, Sendable {
  /// Tonight's state, for the glyph: the same one Tonight leads with. Nil when the state couldn't
  /// be read.
  public var hero: HomeSnapshot.Hero?
  public var text: String
  /// Another block on now, as Tonight's quiet line says it: "Study on until 5:00 pm". The
  /// rectangular widget shows it under the line.
  public var other: String?

  public init(hero: HomeSnapshot.Hero?, text: String, other: String? = nil) {
    self.hero = hero
    self.text = text
    self.other = other
  }

  /// Before the first unlock after a restart the state can't be read: the line claims nothing.
  public static let unread = LockScreenLine(hero: nil, text: Copy.name)

  /// The line and the other block's, read as two sentences.
  public var spoken: String { [text, other].compactMap { $0 }.joined(separator: ". ") }

  /// The line for the state as a reconcile at `now` left it.
  public init(_ state: DuskState, now: Date, calendar: Calendar, config: TollConfig = .defaults) {
    var hero = HomeSnapshot.hero(
      state, sleep: state.lockSleep, now: now, calendar: calendar, config: config)
    // As Tonight: Screen Time off for Dusk is the one way nothing can lock (#45). The widget
    // can't ask iOS, so it reads what the app last recorded.
    if state.setupFinishedAt != nil, state.screenTimeAllowed == false, state.trial.entitled,
      state.off(at: now) == nil
    {
      hero = .screenTimeOff
    }
    let time = { (date: Date) in Copy.time(date, in: calendar) }
    let text: String =
      switch hero {
      case .tonight(let start, _):
        "\(HomeSnapshot.eyebrow(hero, now: now, calendar: calendar)) \(time(start))"
      case .blocked(let until, _): Copy.LockScreen.opensAt(time(until))
      case .paused(let until, _): "\(Copy.Home.pausedUntil) \(time(until))"
      case .away: Copy.Home.locksWhenHome
      case .off, .turnedOff: Copy.Home.isOff
      case .screenTimeOff: Copy.Home.screenTimeOffEyebrow
      case .noBlocks: Copy.Home.noBlocks
      }
    let quiet = hero == .screenTimeOff || hero.isOff
    let other =
      quiet ? nil : HomeSnapshot.otherBlock(state, now: now, calendar: calendar, config: config)
    self.init(hero: hero, text: text, other: other?.text)
  }
}

/// The widget's timeline: the line now, then each time it changes, worked out ahead from the
/// saved state by the same reconcile every process runs, so the times come from the hours, the
/// pause and the free nights as Dusk keeps them and nothing has to wake the widget to change it.
/// Where the phone is can't be known ahead: the line keeps the last place iOS reported, and the
/// app hands the widget a new timeline when that changes.
public struct LockScreenTimeline: Equatable, Sendable {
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

  /// Whether iOS needs this timeline: its lines, or when they change, differ from the one it was
  /// last handed. The first line's time is always now, so only its words count.
  public func differs(from handed: LockScreenTimeline?) -> Bool {
    guard let handed else { return true }
    return entries.map(\.line) != handed.entries.map(\.line)
      || entries.dropFirst().map(\.date) != handed.entries.dropFirst().map(\.date)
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
