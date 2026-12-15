import Foundation

/// The pause on the Lock Screen and in the Dynamic Island (D159): a Live Activity that says when the
/// apps open and lock again, and counts down. It starts with the wait, since iOS lets an app start
/// one only while it's in front and the wait can end with Dusk closed. Its words are true from the
/// moment it starts, whether or not Dusk runs again: in the wait it gives both times ("Apps open
/// 11:41 pm – 11:51 pm") and counts down to the first; once the app sees the apps open it says
/// "Locks again at 11:51 pm" and counts down to that. Every countdown is iOS's, from the times it
/// was given, so nothing has to reach the phone while it runs.
public struct PauseActivity: Codable, Hashable, Sendable {
  /// One pause: its block and the end of its wait, which no other pause shares.
  public var id: String
  /// The paused block's name; nil is the night, as the pause's other words have it (D137).
  public var block: String?
  /// The wait's start: the wait's countdown runs from here.
  public var waitStartedAt: Date
  /// The wait's end: the apps open.
  public var opensAt: Date
  /// The apps lock again.
  public var endsAt: Date
  /// Whether the app has seen the apps open. Only then does it say "Locks again at": in the wait the
  /// apps are still locked, and its words must never say they're open.
  public var open: Bool

  public init(
    id: String, block: String?, waitStartedAt: Date, opensAt: Date, endsAt: Date, open: Bool
  ) {
    self.id = id
    self.block = block
    self.waitStartedAt = waitStartedAt
    self.opensAt = opensAt
    self.endsAt = endsAt
    self.open = open
  }

  /// The Live Activity for the pause under way, or nil. Only while the apps will lock again at its
  /// end: a pause whose block ends first ends with it (`DoorRules.advance`), and nothing locks
  /// again, so "Locks again at" would be wrong. A pause from before D136 is the night's.
  public static func wanted(_ state: DuskState, now: Date, config: TollConfig = .defaults)
    -> PauseActivity?
  {
    guard let door = state.door, let id = state.charged(door),
      let blockEnd = state.runtime.active[id]
    else { return nil }
    let ends =
      door.expiresAt ?? door.waitEndsAt.addingTimeInterval(TimeInterval(door.length(config) * 60))
    guard now < ends, ends < blockEnd, let block = state.block(id) else { return nil }
    return PauseActivity(
      id: "\(id.raw)-\(Int(door.waitEndsAt.timeIntervalSince1970))",
      block: block.isSleep ? nil : block.name,
      waitStartedAt: door.waitEndsAt.addingTimeInterval(-TimeInterval(door.wait(config))),
      opensAt: door.waitEndsAt, endsAt: ends, open: door.phase == .open)
  }

  /// What the app does with the Live Activities iOS has running for Dusk.
  public struct Sync: Equatable, Sendable {
    /// Start this one: nothing running is the pause under way.
    public var start: PauseActivity?
    /// Give the one running this pause, at this place in `running`, these words and times.
    public var update: Int?
    /// End these at once, by their place in `running`: the pause ended, was cancelled or locked
    /// again, or Dusk was closed while it ran and they're left from before.
    public var end: [Int] = []

    public init(start: PauseActivity? = nil, update: Int? = nil, end: [Int] = []) {
      self.start = start
      self.update = update
      self.end = end
    }
  }

  /// Compares what's running with what should be, at every change the app sees and at every
  /// launch, so one left from a pause that ended while Dusk was closed, or force-quit, goes the
  /// next time Dusk runs. At most one runs: a second of the same pause is ended. `shown`: the
  /// pauses already given one; a pause gets one once, so one swiped off the Lock Screen stays off.
  public static func sync(
    wanted: PauseActivity?, running: [PauseActivity], shown: Set<String> = []
  ) -> Sync {
    var sync = Sync()
    var kept = false
    for (index, activity) in running.enumerated() {
      if let wanted, activity.id == wanted.id, !kept {
        kept = true
        if activity != wanted { sync.update = index }
      } else {
        sync.end.append(index)
      }
    }
    if !kept, let wanted, !shown.contains(wanted.id) { sync.start = wanted }
    return sync
  }

  /// Open: "Locks again at 11:51 pm", the pause sheet's own words. In the wait: "Apps open 11:41 pm
  /// – 11:51 pm", which stays true through the minutes open if Dusk is closed and never says so.
  public func title(in calendar: Calendar = .current) -> String {
    let ends = Copy.time(endsAt, in: calendar)
    return open
      ? Copy.Door.locksAt(ends)
      : Copy.LockScreen.opensFromTo(Copy.time(opensAt, in: calendar), ends)
  }

  /// What iOS counts down: to the apps opening in the wait, to their locking again once open. In
  /// the wait it reads 0:00 from the open time if Dusk doesn't run to say they opened.
  public var countdown: ClosedRange<Date> {
    open
      ? min(opensAt, endsAt)...endsAt : min(waitStartedAt, opensAt)...opensAt
  }

  /// Read before the countdown's value: "Opens in", "Time left".
  public var countdownSpoken: String {
    open ? Copy.LockScreen.timeLeft : Copy.LockScreen.opensIn
  }

  /// iOS marks it stale here, and it says the apps locked again: true whichever words it had, with
  /// Dusk closed or not.
  public var staleAt: Date { endsAt }

  /// Once its time has passed and the app hasn't run to end it.
  public func endedTitle(in calendar: Calendar = .current) -> String {
    Copy.LockScreen.lockedAgain(Copy.time(endsAt, in: calendar))
  }

  /// "Pause · Study", "Pause · Night".
  public var subtitle: String { Copy.LockScreen.pauseOf(block) }

  /// What VoiceOver reads for the whole activity; the countdown is read by iOS itself.
  public func spoken(in calendar: Calendar = .current) -> String {
    let words =
      open
      ? title(in: calendar)
      : Copy.LockScreen.opensFromToSpoken(
        Copy.time(opensAt, in: calendar), Copy.time(endsAt, in: calendar))
    return "\(Copy.LockScreen.pauseSpoken(block)). \(words)."
  }
}
