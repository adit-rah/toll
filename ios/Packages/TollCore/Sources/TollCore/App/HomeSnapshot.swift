import Foundation

/// Everything Home shows, decided here and tested; the view only lays it out (docs/architecture.md).
public struct HomeSnapshot: Equatable, Sendable {
  /// What the big time means is the eyebrow's to say (D75): "Apps lock at", "Apps locked until",
  /// "Paused until", "Night ends at".
  public enum Hero: Equatable, Sendable {
    case tonight(start: Date, detail: String)
    case blocked(until: Date, detail: String)
    /// A pause is open (D67): the apps are open until it ends, then locked again until `nightEnd`.
    case paused(until: Date, nightEnd: Date)
    /// In the night's hours, away from home: the apps lock when you're back, until its end.
    case away(end: Date)
    /// Nothing paid for after the free nights ("Off", D70), or Monthly over (D163): why says its
    /// line and its one way on.
    case off(Lapse)
    /// Turned off from Settings (D141), back on then, or when turned on; `detail` says which.
    case turnedOff(until: Date?, detail: String)
    /// Screen Time is off for Dusk after setup: nothing can be blocked, so nothing claims it is (#45).
    case screenTimeOff
    case noBlocks
  }

  /// Where tonight's block runs, for the glyph before the hero's line: at Home, or anywhere on its
  /// hours (D37). Nil when neither applies.
  public enum HeroPlace: Equatable, Sendable {
    case home, anywhere
  }

  public var hero: Hero
  public var pill: Pill?
  /// Set while the night is on: the hero's dots and its "Pause" capsule, from the night's own
  /// pauses (D136).
  public var unlocksLeft: Int?
  /// The night's pauses (D136).
  public var supply: Supply
  /// The night's block, for the hero's Pause.
  public var night: BlockID?
  /// The hero's Pause: the night on with pauses left, and no other block's pause under way (D-7).
  public var nightOffersPause = false
  public var locationBanner: Bool
  public var heroPlace: HeroPlace?
  /// The one way Dusk fails completely: Screen Time switched off after setup (#45). Takes the
  /// location card's place.
  public var screenTimeOff: Bool
  /// The night came back without its apps (#140): after Screen Time off, before location.
  public var recovered: Bool
  /// The night's apps can't be read back on this phone (D133), as after a restore to a new one.
  public var appsLost = false
  /// The price may show (`Selling`, D133): not while anything blocks, nor in the night's hours.
  public var sells = true
  /// Monthly in Apple's billing grace, on until then (D163): the band's note, by day.
  public var billingUntil: Date?
  /// A build older than the state file's `minReader` (#140): it can't save changes.
  public var readOnly: Bool
  /// What floats between the state and the strip, top to bottom: at most one card, then last
  /// night's row (`TonightBand`).
  public var band = TonightBand(items: [])
  /// The band's card, when it's one of Tonight's offers or night cards (#102).
  public var card: TonightCard?
  /// The first heads-up the night would get, for the card that offers it (#104) and the one that
  /// says it's on (#160).
  public var headsUp: HeadsUp?
  /// The words of a gap card, Monday's or the offer (D76).
  public var gapCard: GapCard?
  /// The whole day as a strip, every block on it (D75).
  public var timeline: DayTimeline?
  /// The last seven nights, or the first seven from setup (#103).
  public var bars: [Bar]
  /// Last night, to review, from its end until the next night starts: the strip opens it all day
  /// (#103). The hero keeps saying what tonight holds.
  public var lastNight: Morning?
  /// Last night's row floats in the band: in the morning, until put away, under any card.
  public var lastNightCard: Bool { band.hasLastNight }
  /// Over the big time, what it means: "Apps lock at", "Apps locked until" (D75).
  public var eyebrow: String
  /// With no night to show, the night's editor is the way forward (the audit's dead end).
  public var setNight: BlockID?
  /// The free nights' facts, for the purchase sheet.
  public var freeNights: FreeNights?
  public var otherBlock: OtherBlock?
  /// Under "Apps lock at 10:15 pm": "15 min before bed" (D76). Nil with no gap, or when the hero
  /// isn't the lock to come.
  public var beforeBed: String?
  /// This week's start isn't the person's own (D65, #171): its reason takes `beforeBed`'s line.
  public var heldStart: HeldStart?
  /// In the gap before bed, with the helpers on: whole minutes until bed. Tonight's quiet "Before
  /// bed" capsule and its one card (D80); nil at any other time.
  public var untilBed: Int?
  /// After bed until wake, the same helpers for someone lying awake (D138).
  public var helpersInBed = false
  /// Start dawn under the state (D123): the night it would light, during its lock hours.
  public var startDawn: DawnNight?
  /// Dawn's offer names the next night's end.
  public var dawnEnd: Date?
  /// Turned off, once the free nights' skips are used up: nights off now use them (D146).
  public var offNote: String?
  /// The sky behind it all (D144): its light and the stars the nights have lit.
  public var sky = TonightSky()

  public init(
    state: DuskState, log: [Transition], now: Date, calendar: Calendar,
    config: TollConfig = .defaults, screenTime: Bool = true,
    notifications: NotificationPermission = .allowed, history: [PastNight] = [],
    readOnly: Bool = false, flow: String? = nil, headsUpTurnedOn: Bool = false,
    model: ModelReading? = nil, dawn: DawnContext? = nil, appsLost: Set<BlockID> = [],
    notNowNote: Bool = false
  ) {
    let sleep = state.sleepBlock
    screenTimeOff = state.setupFinishedAt != nil && !screenTime
    recovered = state.nightNeedsApps
    self.appsLost = !recovered && sleep.map { appsLost.contains($0.id) } == true
    sells = Selling.allowed(state, now: now, calendar: calendar)
    self.readOnly = readOnly
    // The hero's times are the lock's, which starts the gap before bed (D76).
    hero = Self.hero(state, sleep: state.lockSleep, now: now, calendar: calendar, config: config)
    // Turned off is the person's choice, and nothing locks either way: the band says Screen Time.
    if screenTimeOff, state.trial.entitled, state.off(at: now) == nil { hero = .screenTimeOff }
    pill = Self.pill(state, now: now, calendar: calendar, config: config)
    supply = Supply(state: state, block: sleep, now: now, calendar: calendar, config: config)
    let nightOn = sleep.map { state.runtime.active[$0.id] != nil } ?? false
    unlocksLeft = nightOn && !screenTimeOff ? supply.left : nil
    night = sleep?.id
    nightOffersPause =
      (unlocksLeft ?? 0) > 0 && (state.door.map { state.charged($0) == sleep?.id } ?? true)
    // Every free night says which it is (D137); with no night there's none to name. Nothing is sold
    // while anything is locked or in the night's hours, away included (D33), so it's a label then.
    if hero == .noBlocks { pill = nil }
    pill?.opens = sells
    if hero == .noBlocks { setNight = sleep?.id }
    // Only a night at home loses anything without Always; with home not set, nothing does (D68).
    // Another block at a place says so on Blocks, since Tonight doesn't mention other blocks.
    locationBanner =
      state.setupFinishedAt != nil && state.location == .scheduleOnly && sleep?.place != nil
    untilBed = Self.untilBed(state, hero: hero, now: now, calendar: calendar)
    helpersInBed = Self.helpersInBed(state, hero: hero, now: now, calendar: calendar)
    var facts = Self.bandFacts(
      state, now: now, calendar: calendar, notifications: notifications, untilBed: untilBed,
      headsUpTurnedOn: headsUpTurnedOn, dawn: dawn)
    facts.screenTimeOff = screenTimeOff
    facts.screenTimeOffInState = hero == .screenTimeOff
    facts.readOnly = readOnly
    facts.recovered = recovered
    facts.appsLost = self.appsLost
    billingUntil = Self.billingUntil(state, sells: sells, now: now, config: config)
    facts.billing = billingUntil != nil
    facts.location = locationBanner
    facts.missedNight = MissedNight.check(
      state, log: log, now: now, calendar: calendar, config: config)
    // Locked by another time zone's hours counts (D148).
    facts.nightOn =
      nightOn || state.lockSleep?.schedule.occurrence(containing: now, calendar: calendar) != nil
    facts.flow = flow
    facts.notNowNote = notNowNote
    heroPlace =
      sleep == nil
      ? nil : state.location == .scheduleOnly ? .anywhere : sleep?.place != nil ? .home : .anywhere
    var day = DayTimeline(state: state, now: now, calendar: calendar, blocking: !screenTimeOff)
    eyebrow = Self.eyebrow(hero, now: now, calendar: calendar)
    let week = Week(
      log: log, now: now, calendar: calendar, since: state.setupFinishedAt, sleep: sleep,
      gap: state.gap, after: state.after, timing: state.timing, sweep: config.sweep.reach,
      off: state.offs)
    bars = week.bars
    // Until the next night starts: once it does, the hero is about it. Turned off the morning
    // after, last night stays to review (D141).
    if hero.reviewsLastNight,
      state.lockSleep?.schedule.occurrence(containing: now, calendar: calendar) == nil,
      var night = Morning(state: state, log: log, now: now, calendar: calendar, config: config)
    {
      // The seven nights up to last night, all day: the card is about last night.
      let upTo = Week(
        log: log, now: night.ended, calendar: calendar, since: state.setupFinishedAt, sleep: sleep,
        gap: state.gap, after: state.after, timing: state.timing, sweep: config.sweep.reach,
        off: state.offs)
      night.week = upTo.bars.markingSleep(
        state.health
          ? PastNight.merged(history: history, state: state, log: log, now: now, calendar: calendar)
          : [], health: state.health)
      night.weekTitle = upTo.firstWeek ? Copy.Morning.firstSeven : Copy.Morning.lastSeven
      if night.outcome == .ran {
        // Only a night that ran can be a landmark; the count reads the night log too (D79).
        let ran = NightsRan.keys(
          state: state, log: log, history: history, now: now, calendar: calendar)
        let sky = NightsRan.sky(ran, state: state, now: now, calendar: calendar, config: config)
        night.landmark = sky.landmark
        night.newStar = Morning.newStar(sky)
        // This phone's first night: nights brought back from the ledger aren't its own (D143).
        let restored = Set(history.filter(\.restored).map(\.night))
        night.read(
          history: history, health: state.health, first: ran.subtracting(restored).count == 1,
          calendar: calendar)
      }
      if let sleep { day.add(lastNight: night, sleep: sleep.id) }
      facts.lastNight = true
      facts.lastNightEnded = night.ended
      facts.lastNightPutAway = state.lastNightSeen == night.night
      lastNight = night
    }
    band = TonightBand(facts, now: now, calendar: calendar, config: config)
    if case .card(let shown) = band.card { card = shown }
    if card == .headsUp || band.card == .headsUpOn {
      headsUp =
        HeadsUp.nights(
          state, screenTime: screenTime, now: now, calendar: calendar, config: config
        ).first
    }
    gapCard = Self.gapCard(
      card, state: state, now: now, calendar: calendar, config: config, insight: model?.insight)
    timeline = day.segments.isEmpty ? nil : day
    if case .tonight = hero {
      heldStart = HeldStart(state, insight: model?.insight)
      if state.lead > 0 { beforeBed = Copy.Gap.beforeBed(state.lead) }
    }
    freeNights = FreeNights(state: state, log: log, now: now, calendar: calendar, config: config)
    if case .off = hero { supply.refillDay = nil }
    if !screenTimeOff {
      otherBlock = Self.otherBlock(state, now: now, calendar: calendar, config: config)
    }
    addDawn(state, context: dawn, now: now, calendar: calendar, config: config)
    addOffNote(state, now: now, calendar: calendar, config: config)
    sky = TonightSky(
      state: state, log: log, history: history, now: now, calendar: calendar,
      off: hero.isOff, config: config)
  }

  // MARK: Parts

  static func hero(
    _ state: DuskState, sleep: Block?, now: Date, calendar: Calendar, config: TollConfig
  ) -> Hero {
    // A night begun in the free nights runs to its end (D141): Off once it has.
    guard sleep.map({ state.runs($0.id) }) ?? state.trial.entitled else {
      return .off(Self.lapse(state, now: now, calendar: calendar, config: config))
    }
    if let off = state.off(at: now) {
      return .turnedOff(
        until: off.until, detail: Copy.TurnOff.until(off.until, now: now, calendar: calendar))
    }
    // Only the night takes the hero; another block that's on is one quiet line under it (D68).
    if let sleep, let end = state.runtime.active[sleep.id] {
      // Only the night's own pause, or one from before D136; a day block's leaves it locked.
      if let door = state.door, state.isPaused(sleep.id), let until = door.expiresAt {
        return .paused(until: min(until, end), nightEnd: end)
      }
      // Only once iOS has said so: a night kept on while its place is unknown isn't "home" (D153).
      let home =
        state.location == .places
          && sleep.place.flatMap { state.presence[$0]?.isInside } == true
        ? Copy.Home.youreHome : nil
      // A change to "Only when I'm home" made tonight waits for the night's end (B-3); the hero
      // says so, as Settings' row does (#129).
      let held = state.homeChangeAt.map { _ in Copy.Home.homeFromNextNight(state.homeIsSet) }
      return .blocked(
        until: end, detail: [home, held].compactMap { $0 }.joined(separator: Copy.middleDot))
    }
    guard let sleep, let start = sleep.schedule.nextStart(after: now, calendar: calendar) else {
      return .noBlocks
    }
    let usesHome = sleep.place != nil && state.location == .places
    let atHome = usesHome && sleep.place.flatMap { state.presence[$0]?.isInside } == true
    if usesHome, !atHome, let night = sleep.schedule.occurrence(containing: now, calendar: calendar)
    {
      return .away(end: night.end)
    }
    // The line under the start says when the apps open again, in words (D140): the strip has it
    // too, but only as a mark. The countdown it replaced said less than the big time above it.
    let opens = Copy.time(
      sleep.schedule.occurrence(containing: start, calendar: calendar)?.end ?? start,
      in: calendar)
    // Home not set (D68), or no location (D37): the night runs on its hours wherever the phone
    // is, and says so plainly.
    if sleep.place == nil || state.location == .scheduleOnly {
      return .tonight(start: start, detail: Copy.Home.opensAt(opens, place: .anywhere))
    }
    // Home set and the phone away: the night waits for home, so the line says so.
    return .tonight(
      start: start, detail: Copy.Home.opensAt(opens, place: atHome ? .atHome : .whenHome))
  }

  /// Over the big time (D75). Tonight's start is "Apps lock at"; a start that isn't tonight names its
  /// day, so a weekday night seen on a Friday doesn't read as tonight. A night starting after
  /// midnight still counts as tonight.
  static func eyebrow(_ hero: Hero, now: Date, calendar: Calendar) -> String {
    switch hero {
    case .tonight(let start, _):
      let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) ?? now
      if calendar.isDate(start, inSameDayAs: now)
        || (calendar.isDate(start, inSameDayAs: tomorrow)
          && calendar.component(.hour, from: start) < 6)
      {
        return Copy.Home.locksAt
      }
      if calendar.isDate(start, inSameDayAs: tomorrow) { return Copy.Home.locksTomorrowAt }
      return Copy.Home.locksOn(
        start.formatted(
          Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone).weekday(.wide)))
    case .blocked: return Copy.Home.blockedUntil
    case .paused: return Copy.Home.pausedUntil
    case .away: return Copy.Home.nightEndsAt
    case .off, .turnedOff: return Copy.Home.isOff
    case .screenTimeOff: return Copy.Home.screenTimeOffEyebrow
    case .noBlocks: return Copy.Home.yourNight
    }
  }
}
