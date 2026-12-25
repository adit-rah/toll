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

  /// The `minReader` this state is written with: the newest that something it holds needs, the
  /// lock's (`SavedLock.reader`) or the rest's. A build from before #155 would drop personal
  /// timing: the person's choice and the week's start, which the next night's record needs. One
  /// from before D123 would drop Dawn's switches, and Start dawn and the reminder with them. A file
  /// with nothing in either loses nothing, so a downgrade still saves for everyone else.
  public var reader: Int {
    max(lock.reader ?? DuskState.minReader, otherReader)
  }

  private var otherReader: Int {
    // A build before D163 would drop Monthly and switch a paying subscriber off after the free
    // nights, and write over the copy the extensions go by.
    if trial.subscription != nil { return 15 }
    // While the free nights run, the nights they skipped: an older build would count them.
    if trial.counting, !trial.skipped.isEmpty { return 11 }
    if dawn.on || dawn.reminder { return 6 }
    return timing.on || !timing.history.isEmpty ? 5 : DuskState.minReader
  }

  /// The lock's part (`Lock`): read as if its fields were here (`state.blocks`).
  public var lock = SavedLock()
  public var schema = DuskState.schema
  public var minReader = DuskState.minReader
  /// The build that last wrote the file, for reading a downgrade.
  public var writtenBy: String?
  public var trial = TrialState()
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
  /// The next heads-up's time and night as the state last written plans them, sent or not (D132).
  public var nextHeadsUp: HeadsUpMark?
  /// The latest night whose heads-up time has passed: it gets no second one, though its lock moves
  /// later (D132).
  public var headsUpNight: Date?

  public init() {}

  /// The night came back from a night record without its apps (`Recovery`), and none have been
  /// chosen since: a choice held for the night's end counts (B-3).
  public var nightNeedsApps: Bool {
    guard recoveredAt != nil, let sleep = sleepBlock, sleep.apps == nil else { return false }
    if case .save(let draft) = pending[sleep.id] { return draft.apps == nil }
    return true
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
}

/// Trial and purchase (P-2 to P-4). `entitled` is worked out by every reconcile so the trial ends on
/// time with the app closed (D23).
public struct TrialState: Codable, Hashable, Sendable {
  /// From the Keychain, so a reinstall does not start a new trial.
  public var start: Date?
  /// Lifetime (D163), as the App Store last answered, so extensions can read it.
  public var purchased = false
  public var entitled = true
  /// The nights the free nights skipped because Dusk was off (D141), by Gregorian day,
  /// `yyyy-MM-dd` as the night ledger keys them (`NightLedger.key`), so a change of time zone
  /// keeps them: at most
  /// `trial.skips`, kept once each has ended, so the turn offs themselves can go.
  public var skipped: Set<String> = []

  /// When the free nights were found over, unbought (D141): kept, so nothing brings them back.
  /// Nil while they run, before setup, or bought.
  public var ended: Date?

  /// When the notice that the skips had run out was due (D146): it's said once, ever.
  public var warned: Date?

  /// Monthly as the app last heard it from StoreKit (D163); nil when this Apple Account never
  /// subscribed. `purchased` stays Lifetime's alone.
  public var subscription: Subscription?

  /// Free nights started, not bought, not subscribed and not over.
  public var counting: Bool { !purchased && !subscribed && start != nil && ended == nil }

  public init() {}
}
