import Foundation

/// Tonight's band (D86): what floats between the state and the strip. Each kind of item has its own
/// part of the day, so kinds rarely meet; where they do, one full card wins by kind, and last
/// night's folded row may sit under it, nearest the strip. Never more than two, and the state never
/// moves (`docs/flows/tonight.md`, "Tonight's band").
public struct TonightBand: Equatable, Sendable {
  /// What an item is for, which says when it may show. A card's priority is this order.
  public enum Kind: Int, CaseIterable, Comparable, Sendable {
    /// Something is wrong (Screen Time off, a build that can't save, a night without its apps,
    /// a night that didn't lock, location short of Always). At any time, until it's fixed; a night
    /// that didn't lock, until the next night starts.
    case problem
    /// About the night itself: Before bed's card in the gap, Monday's card or the week's start before
    /// the lock. They lose their reason once the night has passed, so they come before what can
    /// wait.
    case night
    /// A one-time flow (D92): something a person must decide once, at a calm time.
    case flow
    /// An offer to set something up (home, the heads-up, the gap): at a calm time, and it waits.
    case setup
    /// Last night, folded to one row: from the night's end until noon (D93), or for a night that
    /// ended after noon, as long after its end (D140).
    case review

    public static func < (lhs: Kind, rhs: Kind) -> Bool { lhs.rawValue < rhs.rawValue }
  }

  public enum Item: Hashable, Sendable {
    case screenTimeOff, readOnly, recovered, location
    /// Last night was due and didn't lock, through no choice of the person's (D130).
    case missedNight
    /// The night's apps can't be read back on this phone (D133).
    case appsLost
    /// Apple couldn't renew Monthly and keeps it on while it retries (D163): Manage subscription.
    case billing
    case card(TonightCard)
    /// The answer to the heads-up offer's "Turn on" (#160), once: it's on and when it comes, or
    /// iOS's prompt was refused and only iOS Settings can allow it.
    case headsUpOn, headsUpDenied
    /// The answer to Dawn's "Turn on" (D123), once: it's on, and Start dawn comes at night.
    case dawnOn
    /// A one-time flow, by its id in `Flows.registry`.
    case flow(String)
    case lastNight
    /// After "Not now" on an offer, which is final (D137): Settings keeps it. In the card's place,
    /// once.
    case notNowNote

    /// A confirmation, or the note after "Not now": it says what just happened and goes on its own
    /// after `band.fadeSeconds` (D137). A problem stays until it's fixed, and every other card
    /// until it's answered.
    public var fades: Bool {
      switch self {
      case .headsUpOn, .dawnOn, .notNowNote: true
      default: false
      }
    }

    /// An offer waits for room (D161): where it and last night's row don't both fit above the strip
    /// (a small screen, a long offer), the row shows and the offer comes back once the row has
    /// gone, rather than pushing the strip off the screen. A problem, the night's own card and an
    /// answer to a tap never wait.
    public var waitsForRoom: Bool {
      switch self {
      case .card(let card): card.kind == .setup
      case .flow: true
      default: false
      }
    }

    public var kind: Kind {
      switch self {
      case .screenTimeOff, .readOnly, .recovered, .missedNight, .appsLost, .billing, .location:
        .problem
      case .card(let card): card.kind
      case .headsUpOn, .headsUpDenied, .dawnOn, .notNowNote: .setup
      case .flow: .flow
      case .lastNight: .review
      }
    }
  }

  /// What the band decides from: each item's own facts, already judged, and the night's times.
  /// The band adds only when each kind may show and which wins.
  public struct Facts: Equatable, Sendable {
    public var screenTimeOff = false
    /// The state already says Screen Time is off, with its Turn on (#284): no card says it again,
    /// and nothing else floats while nothing can lock.
    public var screenTimeOffInState = false
    public var readOnly = false
    public var recovered = false
    public var missedNight = false
    public var appsLost = false
    /// Monthly in Apple's billing grace (D163), said only while a price may show (`Selling`): a
    /// payment isn't asked about at night or while anything is locked.
    public var billing = false
    public var location = false
    /// The next lock, bed minus the gap (D76); nil with no night to come.
    public var nextLock: Date?
    /// The night is on now: locked, in the gap, paused, or inside its hours away from home.
    public var nightOn = false
    /// Any block on: no offers while anything is locked (D33).
    public var blocking = false
    public var entitled = true
    /// A night has ended since setup, so an offer has a reason (D68).
    public var nightEnded = false
    /// In the gap, with the helpers on and their card not answered (D80, D85).
    public var beforeBed = false
    /// Monday's gap card is unseen and still this week's night (D76).
    public var gapWeek = false
    /// Personal timing's new start is unseen and its first night hasn't passed (D135).
    public var timingWeek = false
    /// The first setup offer due by its own facts: home, the heads-up, then the gap offer (D72).
    public var setup: TonightCard?
    /// iOS's answer just after the offer's "Turn on" (#160), held in memory until "OK" or the app
    /// goes to the background, so it shows once; nil at any other time.
    public var headsUpAnswer: NotificationPermission?
    /// The heads-up is on but iOS refuses Dusk's notifications, turned off in iOS Settings after
    /// it was allowed (D133). Said with the refused answer's card, at a calm time, until its OK
    /// turns the heads-up off or iOS allows them again.
    public var headsUpRefused = false
    /// Dawn's offer was just answered with "Turn on" (D123), held in memory the same way.
    public var dawnAnswer = false
    /// "Not now" was just tapped on an offer (D137), held in memory until its note fades.
    public var notNowNote = false
    /// The one-time flow due today, if any (`Flows.due`).
    public var flow: String?
    /// Last night can be reviewed (it ran, was away, or had Screen Time off) and the next night
    /// hasn't started; `lastNightPutAway` is its "OK" (D91).
    public var lastNight = false
    /// When last night's lock ended: a night that ended after noon (sleep in the day) keeps its
    /// row `band.lastNightHours` after that, as a 7 am wake keeps it until noon (D140).
    public var lastNightEnded: Date?
    public var lastNightPutAway = false

    public init() {}
  }

  /// Top to bottom: at most one full card, then last night's row, nearest the strip.
  public var items: [Item]

  public init(items: [Item]) {
    self.items = items
  }

  public init(_ facts: Facts, now: Date, calendar: Calendar, config: TollConfig = .defaults) {
    let night = Self.nightOwns(facts, now: now, config: config)
    let card = Self.card(facts, calm: !night && !facts.blocking && facts.entitled)
    let review =
      facts.lastNight && !facts.lastNightPutAway && !night
      && Self.reviewUntil(facts, now: now, calendar: calendar, config: config).map { now < $0 }
        == true
    items = [card, review ? .lastNight : nil].compactMap { $0 }
  }

  /// When last night's row goes: noon, or for a night that ended at or after noon (sleep in the
  /// day), `band.lastNightHours` after its end (D140).
  static func reviewUntil(_ facts: Facts, now: Date, calendar: Calendar, config: TollConfig)
    -> Date?
  {
    let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: now)
    guard let ended = facts.lastNightEnded,
      let endNoon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: ended),
      ended >= endNoon
    else { return noon }
    return ended.addingTimeInterval(TimeInterval(config.band.lastNightHours * 3600))
  }

  /// The one card, by kind. A calm time has no night, nothing locked, and isn't the hour before
  /// the lock.
  static func card(_ facts: Facts, calm: Bool) -> Item? {
    if facts.screenTimeOff { return facts.screenTimeOffInState ? nil : .screenTimeOff }
    if facts.readOnly { return .readOnly }
    if facts.recovered { return .recovered }
    if facts.missedNight { return .missedNight }
    if facts.appsLost { return .appsLost }
    if facts.billing { return .billing }
    if facts.location { return .location }
    // In the place of the card it follows, whatever the time: that card was there a moment ago.
    if facts.notNowNote { return .notNowNote }
    guard facts.entitled else { return nil }
    if facts.nightOn, facts.beforeBed { return .card(.beforeBed) }
    if facts.gapWeek, !facts.blocking, facts.nightEnded { return .card(.gapWeek) }
    if facts.timingWeek, !facts.blocking, facts.nightEnded { return .card(.timingWeek) }
    guard calm else { return nil }
    // What the person just did is answered before anything new is offered.
    switch facts.headsUpAnswer {
    case .allowed?: return .headsUpOn
    case .denied?: return .headsUpDenied
    case .notAsked?, nil: break
    }
    if facts.headsUpRefused { return .headsUpDenied }
    if facts.dawnAnswer { return .dawnOn }
    if let flow = facts.flow { return .flow(flow) }
    if facts.nightEnded, let setup = facts.setup { return .card(setup) }
    return nil
  }

  /// From `band.nightMinutes` before the lock until the night ends, the band belongs to the night:
  /// only a problem or a card about the night shows, and last night's row is done.
  public static func nightOwns(_ facts: Facts, now: Date, config: TollConfig = .defaults) -> Bool {
    if facts.nightOn { return true }
    guard let lock = facts.nextLock else { return false }
    return lock.timeIntervalSince(now) <= TimeInterval(config.band.nightMinutes * 60)
  }

  public var card: Item? { items.first { $0 != .lastNight } }
  public var hasLastNight: Bool { items.contains(.lastNight) }
  public var isEmpty: Bool { items.isEmpty }
}

extension TonightCard {
  /// An offer: its "Not now" is final, and the note after it says Settings keeps it (D137). Monday's
  /// card and the week's start only say something; theirs is "OK".
  public var isOffer: Bool {
    switch self {
    case .home, .headsUp, .gapOffer, .dawn, .beforeBed: true
    case .gapWeek, .timingWeek: false
    }
  }

  /// Before bed's card and Monday's are about the night; the rest are setup offers.
  public var kind: TonightBand.Kind {
    switch self {
    case .beforeBed, .gapWeek, .timingWeek: .night
    case .home, .headsUp, .gapOffer, .dawn: .setup
    }
  }
}
