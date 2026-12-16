import Foundation

/// Everything the app and its extensions share, in one coordinated file in the App Group
/// (docs/architecture.md). Every change of shape or meaning raises `schema` and adds a step to
/// `Migration` ("Data and its evolution" there).
public struct DuskState: Codable, Hashable, Sendable {
  /// 1 was step 2's single-block file; 2 the blocks (D29); 3 added `minReader`, `writtenBy` and
  /// `flows` (#140); 4 the buffer after sleep, each buffer's target and `health` (#144); 5 personal
  /// timing, `timing` (D99, #155); 6 Dawn, `dawn` (D123); 7 the heads-up only when chosen, and the
  /// night whose heads-up has come (D132); 8 the clock's time before it was set forward,
  /// `runtime.clockJump` (D130); 9 each block's own pauses, `supplies`, `Block.pauses` and the
  /// pause's block (D136); 10 the apps a block keeps open inside its categories,
  /// `Block.keptOpen`, and breathing without sound, `Helpers.silent` (D140); 11 Dusk turned off
  /// from Settings, `offs` (D141); 12 when the free nights' skips ran out was said,
  /// `trial.warned` (D146); 13 the night's rules on the days its sleep starts, a bed after
  /// midnight the day after its evening (D151); 14 the places' renewal due since Always was given,
  /// `runtime.alwaysSince` (D153); 15 Monthly as the app last heard it, `trial.subscription`
  /// (D163).
  public static let schema = 15
  /// The oldest schema that may write over a file this build writes. A build below it reads the
  /// file and never writes it, so nothing it can't hold is lost. Raise it to `schema` when a build
  /// starts writing something an older one would misread, or drop to harm: a new enum case, or a
  /// field whose loss changes what happens.
  /// 4: a build from before #144 would drop the buffer after sleep, and end the night at wake.
  /// 5 only while personal timing has something to keep, 6 while Dawn does, 9 while a block's
  /// pauses aren't the defaults, 10 while a block keeps apps open, 11 while Dusk is off, 13 while
  /// the night has a bed after midnight on some nights, 14 while the places' renewal is due, 15
  /// while Monthly is kept (`reader`).
  public static let minReader = 4

  /// The `minReader` this state is written with. A build from before #155 would drop personal
  /// timing: the person's choice and the week's start, which the next night's record needs. One
  /// from before D123 would drop Dawn's switches, and Start dawn and the reminder with them. A file
  /// with nothing in either loses nothing, so a downgrade still saves for everyone else.
  public var reader: Int {
    // A build before D163 would drop Monthly and switch a paying subscriber off after the free
    // nights, and write over the copy the extensions go by.
    if trial.subscription != nil { return 15 }
    // A build before D153 would drop the renewal due and take iOS's stale answers about places:
    // a morning "away" could lift a night locked at home. Only for the moments it's due.
    if runtime.alwaysSince != nil { return 14 }
    // A build before D151 takes the night's days for its evenings: it would show a bed after
    // midnight on the wrong nights, save it so, and this build would move it a second day.
    let nights = (blocks + pending.values.compactMap(\.block)).filter(\.isSleep)
    if nights.contains(where: \.schedule.hasRefiledNight) { return 13 }
    // A build before D141 would lock the nights the person turned Dusk off for, and write over the
    // turn off, so it would stay on after this build came back.
    // While the free nights run, the nights they skipped: an older build would count them.
    if offs.inForce != nil || (trial.counting && !trial.skipped.isEmpty) { return 11 }
    // A build before D136 would give every block the shared three again: a night set to none
    // would offer pauses.
    // A held edit counts too: a "None" waiting for the night's end is the person's.
    let held = pending.values.compactMap(\.block)
    // A build before D140 would lock a kept-open app with the rest of its category: a ride or a
    // medical app the person needs at night.
    if (blocks + held).contains(where: { $0.keptOpenCount > 0 }) { return 10 }
    if (blocks + held).contains(where: { $0.pauses != Block.Pauses() }) { return 9 }
    if dawn.on || dawn.reminder { return 6 }
    return timing.on || !timing.history.isEmpty ? 5 : DuskState.minReader
  }

  public var schema = DuskState.schema
  public var minReader = DuskState.minReader
  /// The build that last wrote the file, for reading a downgrade.
  public var writtenBy: String?
  public var blocks: [Block] = []
  public var places: [Place] = []
  public var presence: [PlaceID: Presence] = [:]
  public var location = LocationMode.places
  /// Edits to a block that was active when they were made; applied when it ends (B-3).
  public var pending: [BlockID: PendingEdit] = [:]
  /// Moves of a place an active block uses; applied when no active block uses it (B-3).
  public var pendingPlaces: [PlaceID: Place] = [:]
  public var door: Door?
  /// When a pause was last asked for, on the block screen or Tonight; the app opens the pause sheet if
  /// it is recent.
  public var doorAskedAt: Date?
  /// The block it was asked for (D136): the block screen's app's, or the line on Tonight it was
  /// tapped on. Nil: the sheet picks.
  public var doorAskedFor: BlockID?
  /// Each block's pauses this week, by block (D136). The pool shared before became the night's.
  public var supplies: [BlockID: UnlockSupply] = [:]
  public var trial = TrialState()
  public var setupFinishedAt: Date?
  /// Screen Time access for Dusk as the app last read it; nil until it has. Extensions can't read it,
  /// so they log what the app saw, and a night with it off is recorded as such (#60).
  public var screenTimeAllowed: Bool?
  /// Tonight cards the user dismissed (#102), by raw value: a kind a later build adds must not stop
  /// this file loading.
  public var dismissedCards: Set<String> = []
  /// The night whose card was put away (its noon-to-noon key): it floats again the next morning,
  /// and the strip opens it meanwhile.
  public var lastNightSeen: Date?
  /// The heads-up before each night, as the person chose it on Tonight's offer or in Settings
  /// (D68, D132): off until they turn it on, whatever iOS allows. Nil only in a file from a build
  /// that had it on by default, until the app settles it against iOS's answer (`HeadsUp.settle`).
  /// iOS's permission decides separately whether it can arrive.
  public var headsUp: Bool? = false
  /// The buffer before sleep, D76's gap. A file from before it keeps its night as it was
  /// (`Gap.existing`).
  public var gap = Gap()
  /// The buffer after waking (#144): the lock ends this long after wake. A file from before it has
  /// none, and is offered it once by the one-time flow "Fit Dusk to your sleep".
  public var after = Gap.none(target: TollConfig.defaults.after.target)
  /// The person chose to read their sleep from Apple Health (#144): the night log is corrected
  /// with Health's sleep, and nothing is read from Health without it.
  public var health = false
  /// Before bed's helpers in the gap (D80): on unless switched off, and the breath's length.
  public var helpers = Helpers()
  /// One-time flows (`Flows`) by id, as each last went: keyed by string, so an id a newer build
  /// adds never stops the file loading.
  public var flows: [String: FlowRecord] = [:]
  /// When the night was brought back from a night record because the file had lost it (#140):
  /// its apps couldn't come back, and Tonight says so until they're chosen.
  public var recoveredAt: Date?
  /// Personal timing (D66, D99): whether the person chose it, and the week's start in force.
  public var timing = Timing()
  /// Dawn (D123): whether it's on, its reminder, and the latest night's run.
  public var dawn = Dawn()
  /// Dusk turned off from Settings (D141), oldest first: the one in force has no `ended`. Ended
  /// ones stay while the free nights count them (bought, `off.keepDays` after), for the nights'
  /// dots and records. One that can't be read is dropped: an unreadable file never means off.
  public var offs: [DuskOff] = []
  public var runtime = RuntimeState()

  public init() {}

  public enum PendingEdit: Codable, Hashable, Sendable {
    case save(Block)
    case delete
  }

  public var sleepBlock: Block? { blocks.first(where: \.isSleep) }

  /// The night came back from a night record without its apps (`Recovery`), and none have been
  /// chosen since: a choice held for the night's end counts (B-3).
  public var nightNeedsApps: Bool {
    guard recoveredAt != nil, let sleep = sleepBlock, sleep.apps == nil else { return false }
    if case .save(let draft) = pending[sleep.id] { return draft.apps == nil }
    return true
  }
  /// The night's block as it runs: the buffer before sleep, sleep, the buffer after (D76, #144).
  /// Its stored hours are sleep, bed to wake; every rule about when it's on reads these.
  public var lockSleep: Block? { sleepBlock.map(locking) }
  /// Every block as it runs: the night's locks the gap before bed.
  public var lockBlocks: [Block] { blocks.map(locking) }

  public func locking(_ block: Block) -> Block {
    guard block.isSleep, lead > 0 || after.minutes > 0 else { return block }
    var lock = block
    lock.schedule = block.schedule.locking(before: lead, after: after.minutes)
    return lock
  }

  /// Minutes the lock starts before sleep now: the buffer before, moved by the week's start when
  /// personal timing holds one (D99). Never below 0: the lock never starts after bed.
  public var lead: Int { max(0, gap.minutes - (timing.inForce?.offset ?? 0)) }

  /// The lead a night ran with, or will by what's in force, from its key: the buffer then, moved by
  /// the start held for that night's week.
  func lead(forNight night: Date, calendar: Calendar) -> Int {
    let hold = timing.hold(forNight: night).flatMap { hold in
      Timing.week(hold.start) == Timing.week(NightRecordLine.key(night, calendar: calendar))
        ? hold : nil
    }
    return max(0, gap.minutes(forNight: night) - (hold?.offset ?? 0))
  }

  /// One side's buffer.
  public subscript(side: Gap.Side) -> Gap {
    get { side == .before ? gap : after }
    set {
      switch side {
      case .before: gap = newValue
      case .after: after = newValue
      }
    }
  }
  public func block(_ id: BlockID) -> Block? { blocks.first { $0.id == id } }
  public func place(_ id: PlaceID?) -> Place? { id.flatMap { id in places.first { $0.id == id } } }

  public var isBlocking: Bool { !runtime.active.isEmpty }
  /// A block may be shown as on: free nights left or bought, or it began before they ended and
  /// is running out (D141). Tonight's state, its strip, Blocks and the band all use this.
  public func runs(_ block: BlockID) -> Bool { trial.entitled || runtime.active[block] != nil }
  /// Dusk is off now, as a screen says it (D141): the reconcile that ends it at `until` may not
  /// have run yet.
  public func off(at now: Date) -> DuskOff? {
    offs.inForce.flatMap { $0.holds(at: now) ? $0 : nil }
  }
  public var activeBlocks: [Block] { blocks.filter { runtime.active[$0.id] != nil } }
}

/// Trial and purchase (P-2 to P-4). `entitled` is worked out by every reconcile so the trial ends on
/// time with the app closed (D23).
public struct TrialState: Codable, Hashable, Sendable {
  /// From the Keychain, so a reinstall does not start a new trial.
  public var start: Date?
  /// Legacy Edition (D163), as the App Store last answered, so extensions can read it.
  public var purchased = false
  public var entitled = true
  /// The nights the free nights skipped because Dusk was off (D141), by Gregorian day,
  /// `yyyy-MM-dd` as the night ledger keys them (`NightLedger.key`), so a change of time zone
  /// keeps them: at most
  /// `off.trialSkips`, kept once each has ended, so the turn offs themselves can go.
  public var skipped: Set<String> = []

  /// When the free nights were found over, unbought (D141): kept, so nothing brings them back.
  /// Nil while they run, before setup, or bought.
  public var ended: Date?

  /// When the notice that the skips had run out was due (D146): it's said once, ever.
  public var warned: Date?

  /// Monthly as the app last heard it from StoreKit (D163); nil when this Apple Account never
  /// subscribed. `purchased` stays Legacy Edition's alone.
  public var subscription: Subscription?

  /// Free nights started, not bought, not subscribed and not over.
  public var counting: Bool { !purchased && !subscribed && start != nil && ended == nil }

  public init() {}
}

/// What reconcile keeps between runs.
public struct RuntimeState: Codable, Hashable, Sendable {
  /// Active blocks and the end of the occurrence each is on for. The block screen reads it.
  public var active: [BlockID: Date] = [:]
  /// Each block's latest occurrence end seen; a block only starts for an occurrence that began after
  /// it (B-4).
  public var lastEnd: [BlockID: Date] = [:]
  /// Wall clock minus monotonic clock, renewed whenever a reconcile starts with nothing active (D12).
  public var clockAnchor: ClockAnchor?
  /// The windows the DeviceActivity schedules were last set to, so they are only replaced on a change.
  public var scheduledWindows: [TimeWindow]?
  /// The wait end of the pause whose schedule was started, so it is started once and stopped once.
  public var scheduledDoor: Date?
  /// The next heads-up's time and night as the state last written plans them, sent or not (D132).
  public var nextHeadsUp: HeadsUpMark?
  /// The latest night whose heads-up time has passed: it gets no second one, though its lock moves
  /// later (D132).
  public var headsUpNight: Date?
  /// The clock was set forward: the anchor it was set from, kept until the clock comes back or
  /// real time catches up, so no night end it never reached is noted (D130).
  public var clockJump: ClockJump?
  /// Always was given after being short of it, at this trusted time, and the places iOS kept
  /// unwatched below Always haven't been added afresh yet (D153): their kept answers are stale.
  /// Set by `.location(.places)`, cleared by `.placesRenewed` once the app has renewed them; while
  /// it's set, a launch renews them again.
  public var alwaysSince: Date?

  public init() {}
}

/// The anchor from before a forward jump of the clock, and the time the clock was found at.
public struct ClockJump: Codable, Hashable, Sendable {
  public var from: ClockAnchor
  public var to: Date

  public init(from: ClockAnchor, to: Date) {
    self.from = from
    self.to = to
  }
}

/// Ties the wall clock to the monotonic clock within one boot.
public struct ClockAnchor: Codable, Hashable, Sendable {
  public var bootID: String
  public var offset: TimeInterval

  public init(bootID: String, offset: TimeInterval) {
    self.bootID = bootID
    self.offset = offset
  }

  init(wall: Date, monotonic: MonotonicInstant) {
    self.init(
      bootID: monotonic.bootID, offset: wall.timeIntervalSinceReferenceDate - monotonic.seconds)
  }

  func now(_ monotonic: MonotonicInstant?) -> Date? {
    guard let monotonic, monotonic.bootID == bootID else { return nil }
    return Date(timeIntervalSinceReferenceDate: offset + monotonic.seconds)
  }
}
