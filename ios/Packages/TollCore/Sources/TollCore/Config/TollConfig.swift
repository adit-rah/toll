import Foundation

/// Every tunable (MVP spec §10). Starting values, expected to change; nothing else holds a number.
public struct TollConfig: Codable, Sendable, Equatable {
  public struct Window: Codable, Sendable, Equatable {
    public init() {}
    /// Window start is wake time minus this many hours.
    public var leadHours = 8.5
  }

  public struct Home: Codable, Sendable, Equatable {
    public init() {}
    /// Home's circle unless the person picks another size (D153). Apple gives no minimum for a
    /// region, but iOS reports a crossing only once the phone is a cushion past the edge (about
    /// 200 m for testing, in its guide), so a smaller circle doesn't tell home apart any sooner;
    /// it only lets a poor fix at home land outside it. Kept until the device rows measure 100.
    public var radiusMeters = 150.0
    /// The sizes the home map offers, smallest first (D153): inside the 1–400 m Apple says work
    /// better, and no smaller than 100 m until a phone shows arrivals and departures hold there.
    public var radiusChoices: [Double] = [100, 150, 300]

    /// How long the home map waits for a fix fit for its smallest size before taking one fit for
    /// the default (D153).
    public var fixPatienceSeconds = 8.0

    /// A size the home map offers, or the default for any other.
    public func size(_ meters: Double) -> Double {
      radiusChoices.contains(meters) ? meters : radiusMeters
    }

    /// The least accurate fix that may place home after waiting this long: a third of the
    /// smallest size, so Small's edge is where the person thinks it is; after the patience, a
    /// third of the default, which still puts home well inside a Small circle (D153).
    public func fixAccuracy(waited seconds: Double) -> Double {
      let size = seconds < fixPatienceSeconds ? radiusChoices.min() ?? radiusMeters : radiusMeters
      return size / 3
    }
  }

  public struct Door: Codable, Sendable, Equatable {
    public init() {}
    /// The wait before a pause (D67); cancelling it costs nothing. The night's, and a new block's.
    public var waitSeconds = 60
    /// How long a block's shield lifts for (D67). The night's, and a new block's.
    public var minutes = 10
    public var regretSeconds = 120
    /// What a day block may choose instead (D136); the night keeps the two above.
    public var waitChoices = [30, 60, 120, 300]
    public var minuteChoices = [5, 10, 15, 30]
    /// The pause's DeviceActivity interval runs this much past its minutes, so its end backs up
    /// the warning that ends it (D31).
    public var backupMinutes = 5
  }

  public struct Unlocks: Codable, Sendable, Equatable {
    public init() {}
    /// Pauses a week: each block's own, the night's and a new block's to start with (D136).
    public var max = 3
    /// What a block may choose, 0 being none (D136).
    public var weekly = 0...7
    /// The weekday whose night starts a new week of pauses (`Calendar` numbering, 1 = Sunday): 2 is
    /// Monday (D67). Unused pauses don't carry over.
    public var refillWeekday = 2
  }

  public struct Blocks: Codable, Sendable, Equatable {
    public init() {}
    /// The canvas draws seven on Blocks · 8 time windows; windows are the limit that bites (D45).
    public var max = 8
    /// Across every block (D29); iOS refuses a shield of more than 50 by name.
    public var maxApps = 40
    /// Apps and sites one block keeps open inside its categories (D140), counted apart from
    /// `maxApps`: they're the category's exceptions, not shielded by name. A few is the need (a
    /// ride, a messaging or a medical app), and the list stays short enough to read.
    public var maxKeptOpen = 10
    /// Distinct time windows across every block: each needs a window and a sweep schedule, and
    /// DeviceActivity monitors at most 20 (docs/architecture.md).
    public var maxWindows = 8
    /// A block's name fits one line on the block screen's title (#62).
    public var maxNameLength = 24
    /// More other blocks than this fold into one row on Blocks, so the night still leads with all
    /// eight (#110; the canvas draws three rows before the list runs long).
    public var foldAbove = 3
    /// The hours a new block starts with, by kind, so adding one is a kind, the apps and Save (#89).
    /// Study, Work and Other share 9 to 5 on weekdays: blocks with the same hours share one time
    /// window (D40), so the defaults don't use up the eight.
    public var study = Hours(start: ClockTime(hour: 9), end: ClockTime(hour: 17))
    public var work = Hours(start: ClockTime(hour: 9), end: ClockTime(hour: 17))
    public var gym = Hours(start: ClockTime(hour: 18), end: ClockTime(hour: 19))
    public var other = Hours(start: ClockTime(hour: 9), end: ClockTime(hour: 17))
  }

  /// One default rule: a window on some days.
  public struct Hours: Codable, Sendable, Equatable {
    public var start: ClockTime
    public var end: ClockTime
    public var days: Set<Weekday>

    public init(start: ClockTime, end: ClockTime, days: Set<Weekday> = Weekday.weekdays) {
      self.start = start
      self.end = end
      self.days = days
    }
  }

  public struct Trial: Codable, Sendable, Equatable {
    public init() {}
    /// A week of the Sleep block's nights (P-2; back from D78's 14, founders, 2026-11-30).
    public var nights = 7
  }

  /// Monthly (D163).
  public struct Subscription: Codable, Sendable, Equatable {
    public init() {}
    /// Past the end StoreKit last gave, Monthly keeps nights locking this many days more while
    /// Dusk hasn't heard from StoreKit since. A renewal lands without Dusk opening and the
    /// extensions can't ask, so a paying subscriber is never switched off on an old copy; a week
    /// covers a phone offline over a trip, and bounds what a subscription that did end can run on
    /// unopened. Opening Dusk checks, and a renewal turns it straight back on.
    public var checkGraceDays = 7
    /// The notice that opening Dusk checks the subscription comes at this hour the day before that
    /// grace runs out, while it renews and Dusk hasn't heard of a renewal (D163); never inside a
    /// night's hours.
    public var noticeHour = 12
  }

  /// Dusk's own record of each night in the Keychain (D143), one item a year.
  public struct Ledger: Codable, Sendable, Equatable {
    public init() {}
    /// The first year a night can be in it: Dusk's first nights.
    public var firstYear = 2026
    /// Reach times kept a night, the latest: enough for Your sleep's hours, and a year's item
    /// stays under 32 KB even if every night had more.
    public var tapsPerNight = 8
    /// Days from this phone's first own night before it may make a missing iCloud copy: time for
    /// iCloud Keychain to bring a new phone the old phone's item, which a copy of its own could
    /// replace.
    public var shareAfterDays = 2
  }

  public struct HeadsUp: Codable, Sendable, Equatable {
    public init() {}
    /// The one notification comes this long before each night (D68).
    public var leadMinutes = 20
    /// Nights scheduled at once, so each still gets its heads-up while the app stays closed.
    public var nightsAhead = 7
  }

  /// The lock starts a gap before bed, and the gap grows with smooth weeks (D76). The weekly rule's
  /// numbers are `datascience/sim/gap_rule.py`'s, so the app does what the simulator measured.
  public struct Gap: Codable, Sendable, Equatable {
    public init() {}
    /// A new install's gap, the founders' choice: long enough to wind down from the first night,
    /// half the target. A person may start lower. Installs from before D76 keep 0 and are offered
    /// this once.
    public var start = 30
    public var step = 15
    /// The target everyone grows toward, and the most the weekly rule grows either buffer, whatever
    /// target was chosen or fitted (D135): more is a fixed buffer, chosen by hand.
    public var cap = 60
    public var manualMax = 90
    /// Settings' fixed gap moves in these steps, 0 to `manualMax`.
    public var manualStep = 15
    /// A smooth week: the lock ran at least this many nights, at most `smoothMaxPauses` pauses
    /// started inside the gap, and Screen Time was never off.
    public var smoothMinNights = 4
    public var smoothMaxPauses = 1
    /// A hard week: at least this many pauses started inside the gap.
    public var hardPauses = 2
    /// After Screen Time is switched off, the next this many Mondays don't grow it.
    public var offFreezeWeeks = 2
    /// After an ease, smooth weeks in a row before it grows again.
    public var smoothAfterEase = 2
    /// The monitor wakes this many minutes after noon every day (#127), so Monday's judgement runs
    /// with Dusk closed. The week turns at noon (D70); a wake a moment early would still be in the
    /// old week.
    public var turnDelayMinutes = 1
  }

  /// The buffer after sleep (#144): apps stay locked this long after waking, growing by the same
  /// weekly rule as the gap before sleep, toward its own target.
  public struct After: Codable, Sendable, Equatable {
    public init() {}
    /// A new install's, the founders' choice: on from the first night, for a calmer start to the
    /// morning, and smaller than the gap before. 0 switches it off.
    public var start = 15
    /// One smooth week reaches the target, with D76's step.
    public var step = 15
    /// What it grows toward.
    public var target = 30
    public var manualMax = 60
    public var manualStep = 15
  }

  /// Reading past sleep from Apple Health (#144): the usual time asleep and awake, from the
  /// circular median of recent nights.
  public struct Health: Codable, Sendable, Equatable {
    public init() {}
    /// How far back the estimate reads: four weeks hold both kinds of night several times.
    public var lookbackDays = 28
    /// Fewer nights than this and Dusk asks instead: a week is the least that says "usually".
    public var minNights = 7
    /// Weekends are shown apart when either median differs by this much; less is noise.
    public var weekendSplitMinutes = 45
    /// Each kind of night needs this many for its own median.
    public var minWeekendNights = 3
    /// The usual times are rounded to this, as people say them ("around 11:20 pm").
    public var roundMinutes = 5
    /// A night's samples run from this hour of the evening to this hour the next day.
    public var nightStartHour = 18
    public var nightEndHour = 14
    /// Night records this recent are corrected with Health's sleep (D92's `rev`).
    public var correctDays = 7
  }

  /// Your sleep's measures and their trends (#87): the person's first nights against their last
  /// week. Night to night, falling asleep varies by about 30 minutes, so a change is said only when
  /// it clears both a floor and the person's own noise (a Welch test at `z`); in simulation, with
  /// heavy-tailed nights of no real change, that claims a change about 4% of the time.
  public struct Trends: Codable, Sendable, Equatable {
    public init() {}
    /// The first nights with a value set where the person started.
    public var baselineNights = 7
    /// The nights up to last night that say where they are now.
    public var recentNights = 7
    /// A measure shows once the recent nights hold this many values: a person's average time of
    /// falling asleep is already reliable after three nights.
    public var minShow = 3
    /// A change is compared only with this many recent values, apart from the first nights.
    public var minRecent = 5
    /// Each value and comparison is a mean with this share of the highest and lowest nights set
    /// aside, so one wild night can't make or hide a change (#165).
    public var trim = 0.2
    /// The chance of saying a change that isn't there at the first weekly look; the k-th look's is
    /// this times k^−spendPower, so over every look it stays under 5% (`datascience/reports/trends.md`).
    public var miss = 0.02
    public var spendPower = 2.0
    /// The first nights' own noise stands for their error once it is more than this times the
    /// weeks' since: a person who calmed down isn't told of a change in level that isn't there
    /// (#173). 0 never.
    public var firstNoiseRatio = 1.5
    /// The smallest change worth saying, for times and minutes asleep.
    public var floorMinutes = 15.0
    /// For reaches a night.
    public var floorReaches = 0.5
    /// How steady a time is takes longer to know (weeks, not days), so it reads two weeks.
    public var steadyNights = 14
    public var minSteady = 7
    public var minSteadyRecent = 10
    public var floorSteady = 10.0
    /// Each night's steadiness is its distance from the middle of the nights this many days either
    /// side of it, so a usual time that moves reads in Asleep by, not as unsteady nights (#173).
    public var steadyAround = 3
    /// Each measure's chart: the last this many nights.
    public var chartNights = 14
  }

  /// Which locks were on time, and the nights Your sleep counts them over (`LockRule`, #313).
  /// Starting values, to be checked against real nights: iOS wakes the monitor late.
  public struct Record: Codable, Sendable, Equatable {
    public init() {}
    /// A lock this many minutes after it was due is still on time.
    public var lateMinutes = 5
    /// After an arrival home past the start: the lock follows the place, not a schedule.
    public var arrivalMinutes = 10
    public var nights = 30
  }

  /// The buffers' targets (`BufferSuggestion`, #145). A new person gets the recommended baseline
  /// (D97): Health can't say how long someone takes to fall asleep. With enough of their own weeks
  /// a side's target is fitted from them, inside the founder's bounds. The numbers are
  /// `datascience/economy/suggest.py`'s, studied in `datascience/reports/buffers.md`.
  public struct Suggestion: Codable, Sendable, Equatable {
    public init() {}
    /// The baseline, and the fallback with too few weeks.
    public var before = 60
    public var after = 30
    /// What a fitted target may be: before sleep never more than 90 by suggestion; after waking
    /// no more than the baseline, since nothing has tested a longer one.
    public var beforeLow = 30
    public var beforeHigh = 90
    public var afterLow = 15
    public var afterHigh = 30
    /// Judged weeks (smooth, hard or Screen Time off) a side needs before its target is fitted:
    /// fewer say too little about a person's edge.
    public var minWeeks = 4
    /// Only the latest weeks count; people change.
    public var lookbackWeeks = 12
    /// Past the baseline only after this many smooth weeks in a row at the top level, with no
    /// pause in the buffer, and only with Health's sign below.
    public var raiseSmoothWeeks = 3
    /// Health's sign: on at least `healthNights` nights the lock ran, the median person fell
    /// asleep this many minutes or more after planned sleep.
    public var lateOnsetMinutes = 20
    public var healthNights = 14

    public func bounds(_ side: TollCore.Gap.Side) -> ClosedRange<Int> {
      side == .before ? beforeLow...beforeHigh : afterLow...afterHigh
    }
  }

  /// Personal timing (D66, D99): the week's start the sleep model may choose around the plan.
  public struct Timing: Codable, Sendable, Equatable {
    public init() {}
    /// Minutes from the plan, the artifact's actions (`sleep-model.v2`): earlier, the plan, later.
    public var offsets = [-30, 0, 30]
    /// Earlier only while the buffer before sleep is at most this, the target everyone grows toward
    /// (D101): past it, an earlier start is a longer evening than anyone was offered.
    public var earlierUpTo = 60
    /// A week's start is chosen only this long or more before the night's lock, so an earlier one
    /// still leaves the heads-up and Tonight's hour before the lock as they were (D68, `band`).
    public var chooseBeforeMinutes = 90
    /// Offered once this many of the night's hours have ended since setup: the first week (D65).
    /// Not on the morning the last of them ends, the free nights' last (`Flows.timing`).
    public var offerAfterNights = 7
    /// Offered, and a week's start drawn, only with this many nights of sleep in Apple Health in the
    /// last `sleepLookbackDays` (D135). The model learns only from Health's sleep, and needs 5
    /// nights to tell how much a person's nights vary (D113); two weeks covers the first week the
    /// offer waits for, with room for nights the watch was charging. Without them the lock would
    /// move for nothing: a person who refused Health, or has no watch or sleep app, has none.
    public var minSleepNights = 5
    public var sleepLookbackDays = 14
    /// The model shows nothing before this many usable nights (D113): the offer says it's slow.
    /// The artifact's `insight.min_nights`; a test checks they agree.
    public var insightAfterNights = 28

    /// The most a week's start moves either way, for the words that promise it.
    public var mostMinutes: Int { offsets.map(abs).max() ?? 0 }
  }

  public struct Sky: Codable, Sendable, Equatable {
    public init() {}
    /// Nights the lock ran that make a quiet landmark morning, the only times the sky can be
    /// shared (D79).
    public var landmarks = [7, 30, 100, 365]
    /// The hour, on the phone's clock, each of the sky's three lights starts when the screen opens:
    /// the evening's dusk glow, the night's almost none, the morning's pale blue-grey.
    public var eveningFromHour = 16
    public var nightFromHour = 21
    public var morningFromHour = 5
    /// Tonight's sky (D144) is a day sky from this hour until the evening's.
    public var tonightDayFromHour = 8
    /// Its background stars as nights are lit (in Dark; Light has no sky): from the first count and
    /// opacity to the second, about 95% of the way by three times `tonightGrowthNights`, then
    /// level. Each star's radius is between the two radii; `tonightGlowShare` of them are a little
    /// larger with a soft glow. Your sky's stars, drawn whole with a halo, stay the brightest.
    public var tonightStarsFrom = 25
    public var tonightStarsUpTo = 60
    public var tonightBrightnessFrom = 0.45
    public var tonightBrightnessUpTo = 0.85
    public var tonightGrowthNights = 33.0
    public var tonightRadiusFrom = 0.8
    public var tonightRadiusUpTo = 1.6
    public var tonightGlowShare = 0.1
    /// By day, in Dark only: a faint scatter of the first few stars. 0 for none.
    public var tonightDayStars = 6
    public var tonightDayBrightness = 0.25
    /// Tonight's nebula (D145): each cloud drifts at most this many points from its place, once
    /// round in `tonightNebulaPeriod` seconds, redrawn this many times a second. Slow enough to be
    /// barely noticed: under a point a second.
    public var tonightNebulaDrift = 8.0
    public var tonightNebulaPeriod = 80.0
    public var tonightNebulaFrameRate = 10.0
    /// Tonight's stars answer a tilt of the phone (D169), each layer moving at most this many points:
    /// the dust, farthest, most, and the few glowing stars, nearest, least.
    public var tonightTiltDust = 6.0
    public var tonightTiltFaint = 4.0
    public var tonightTiltBright = 2.0
    /// How large a tilt gets about three quarters of the way there, as a share of gravity (0.35 is
    /// about 20 degrees); how long the stars take to follow it, and to settle back once the phone is
    /// held still; and how many times a second it's read.
    public var tonightTiltReach = 0.35
    public var tonightTiltFollowSeconds = 0.2
    public var tonightTiltRestSeconds = 4.0
    public var tonightTiltRate = 30.0
    /// Tonight's sky inside the night's hours, under the Night palette (D166): false keeps the
    /// hour's warm sky behind Night's words; true is true black with the stars alone.
    public var tonightBlackAtNight = false
    /// Pulling Tonight or Your sleep past the top (D154): the space above the sky has a far and a
    /// near layer of stars, which come down at these shares of the pull (the sky's edge comes down
    /// at the whole of it), from a field this many points tall, with this many stars in each.
    public var overscrollFarDepth = 0.35
    public var overscrollNearDepth = 0.7
    public var overscrollField = 480.0
    public var overscrollFarStars = 90
    public var overscrollNearStars = 40
  }

  /// Before bed's three helpers in the gap (D80). The breath is about 6 a minute: the tone gets
  /// louder while breathing in and softer while breathing out (D129).
  public struct Helpers: Codable, Sendable, Equatable {
    public init() {}
    /// How long the tone plays; Settings › Before bed moves it within `breathRange`.
    public var breathMinutes = 3
    public var breathMinMinutes = 1
    public var breathMaxMinutes = 10
    public var inhaleSeconds = 4.5
    public var exhaleSeconds = 5.5
    /// The tone comes in over this many seconds, and fades over the last `fadeOutSeconds`.
    public var fadeInSeconds = 3.0
    public var fadeOutSeconds = 15.0
    /// The tone is a soft chord, F3, C4, F4 and A4, that holds its pitch: a sine that slid with
    /// the breath was unsettling, so only the loudness follows it (D129). The low F is the
    /// strongest and the top note the quietest, so it stays warm, not bright.
    public var chordHz = [174.6, 261.6, 349.2, 440.0]
    public var chordWeights = [1.0, 0.6, 0.45, 0.25]
    /// Each note is doubled this much sharper. The pair beats slowly, a soft chorus that keeps the
    /// held chord from sounding bare.
    public var chordDetune = 1.003
    /// Its loudness at the top of a breath, 0 to 1 of the phone's volume. The chord's peak, every
    /// note in step, is never past it, so it's no louder than the old sine at the same volume.
    public var loudness = 0.3
    /// The bottom of a breath's loudness, 0 to 1 of the top: much quieter, so the breath is easy
    /// to follow, but never silent.
    public var loudnessFloor = 0.2
    /// Breathing without sound (D140): each in-breath's swell at its top, 0 to 1 of the phone's
    /// haptic strength, and how sharp it feels, 0 a soft hum, 1 a click. Soft and low, so it reads
    /// as the breath, not as an alert.
    public var swellIntensity = 0.5
    public var swellSharpness = 0.1

    public var breathRange: ClosedRange<Int> { breathMinMinutes...breathMaxMinutes }
  }

  /// One-time flows for people already using Dusk (#140, `Flows`). None in the hour before the
  /// lock: that's `band.nightMinutes`, the band's own, so a flow is never due when the band can't
  /// show it.
  public struct OneTimeFlows: Codable, Sendable, Equatable {
    public init() {}
    /// Offered at most this many times; "Not now" on the last applies its defaults. One: "Not now"
    /// on any offer is final, and Settings keeps the choice (D137).
    public var offers = 1
  }

  /// The sweep after each window (D14, D130): one DeviceActivity interval that wakes the monitor at
  /// its start, at its warning and at its end, so no shield outlives its night (B-4) though one or
  /// two of the wakes are missed or come while the phone is off.
  public struct Sweep: Codable, Sendable, Equatable {
    public init() {}
    /// Its start, after the window's end, so the two never come together.
    public var delayMinutes = 1
    /// Its warning, from its start: the second chance, where the sweep used to end.
    public var warningMinutes = 15
    /// Its length: the end is a last chance for a phone that was off through the first two.
    public var minutes = 120

    /// From a window's end to the sweep's last wake: a late end line still counts with its night
    /// (`NightKeys`, D140).
    public var reach: TimeInterval { TimeInterval((delayMinutes + minutes) * 60) }
  }

  /// With nothing on, the wall clock ahead of the monotonic anchor by more than this was set
  /// forward: night ends are noted only up to the anchored time, so setting the clock forward and
  /// back can't skip a night (D13, D130).
  public struct Clock: Codable, Sendable, Equatable {
    public init() {}
    public var jumpMinutes = 5
    /// The window turning active this soon after the launch's wake doesn't wake the engine again
    /// (`LaunchWake`, D158): nothing has had time to change.
    public var launchRepeatSeconds = 5.0
  }

  /// Tonight's band (`TonightBand`): from this many minutes before the lock, it belongs to the
  /// night. Offers wait for tomorrow and last night's row is done; the heads-up (20 min) and Before
  /// bed's gap come inside it.
  public struct Band: Codable, Sendable, Equatable {
    public init() {}
    public var nightMinutes = 60
    /// Last night's row stays until noon (D93); a night that ended after noon, sleep in the day,
    /// keeps it this long after its end, as a 7 am wake keeps it until noon (D140).
    public var lastNightHours = 5
    /// A confirmation ("Heads-up on", "Dawn is on") or the note after "Not now" stays this long,
    /// then fades on its own (D137). Problems stay until fixed.
    public var fadeSeconds = 6
  }

  /// Turning Dusk off from Settings (D141).
  public struct Off: Codable, Sendable, Equatable {
    public init() {}
    /// "For a week" comes back on when the night this many nights on, tonight's the first, ends.
    public var weekNights = 7
    /// An ended turn off is kept this many days, for the nights' dots and records, unless the free
    /// nights are still counting: then until they end or Dusk is bought.
    public var keepDays = 14
    /// At most this many kept, the oldest dropped first.
    public var kept = 30
    /// Nights Dusk was off for that the free nights skip, over all of them; after that, a night
    /// off counts as any other. Bounds what turning off each night can add to them.
    public var trialSkips = 7
    /// The one notice that they've run out comes at this hour of the day the last skipped night
    /// ends (D146), or at its end if that's later.
    public var warningHour = 12
  }

  /// Dawn (D123): the screen dark until the rise, then full light past the night's end.
  public struct Dawn: Codable, Sendable, Equatable {
    public init() {}
    /// The rise takes the minutes before the night ends; full light then holds `afterMinutes`.
    public var minutes = 30
    public var afterMinutes = 30
    /// Unplugged, Dawn needs this much battery to start, and stops at `stopBattery`.
    public var startBattery = 0.4
    public var stopBattery = 0.2
    /// Leaving takes a hold this long; a tap shows the time this long; See it lasts this long.
    public var holdSeconds = 3
    public var tapSeconds = 10
    public var previewSeconds = 15
    /// Handed back in the dark part, the screen is at most this bright, so leaving at 3 am isn't a
    /// flash of the daytime brightness saved hours before (D134). From the rise on, the person's.
    public var leaveBrightness = 0.1
    /// See it's dark part and full light, as shares of its seconds; the rise takes the rest.
    public var previewDark = 0.15
    public var previewFull = 0.2
    /// Brightness and the whole screen's wash climb as the rise's share to this power, so the
    /// first minutes are a low red glow and the light comes on late, as the sky's does.
    public var curve = 2.0
    /// The colour warms as the rise's share to this power, so it stays deep red for the first
    /// minutes, is amber by two thirds of the way and warm white at the end.
    public var warmthCurve = 1.5
    /// The dark part checks the clock, the battery and the heat this often; the rise is redrawn
    /// every `stepSeconds`, in steps too small to see (design §2.5).
    public var checkSeconds = 60
    public var stepSeconds = 2
    /// iOS 26's iPhones with LCD screens, by model identifier, where black still glows: iPhone 11,
    /// and SE 2nd and 3rd generation. Dawn isn't offered on them.
    public var lcdModels: Set<String> = ["iPhone12,1", "iPhone12,8", "iPhone14,6"]
  }

  /// The Lock Screen widget's timeline (D159).
  public struct LockScreen: Codable, Sendable, Equatable {
    public init() {}
    /// It looks this far ahead, with at most this many changes of line; iOS asks again after.
    public var horizonHours = 36
    public var maxEntries = 12
    /// A state that couldn't be read (before the first unlock after a restart) is tried again
    /// this soon; no timeline is asked for again sooner.
    public var retryMinutes = 15
  }

  public var window = Window()
  public var home = Home()
  public var door = Door()
  public var unlocks = Unlocks()
  public var trial = Trial()
  public var subscription = Subscription()
  public var ledger = Ledger()
  public var blocks = Blocks()
  public var headsUp = HeadsUp()
  public var gap = Gap()
  public var after = After()
  public var health = Health()
  public var trends = Trends()
  public var record = Record()
  public var suggestion = Suggestion()
  public var timing = Timing()
  public var sky = Sky()
  public var helpers = Helpers()
  public var flows = OneTimeFlows()
  public var band = Band()
  public var sweep = Sweep()
  public var clock = Clock()
  public var dawn = Dawn()
  public var off = Off()
  public var lockScreen = LockScreen()

  public init() {}

  public static let defaults = TollConfig()

  /// One side's numbers: before sleep is D76's gap; after waking its own (#144).
  public func limits(_ side: TollCore.Gap.Side) -> TollCore.Gap.Limits {
    switch side {
    case .before:
      .init(
        start: gap.start, step: gap.step, target: gap.cap, manualMax: gap.manualMax,
        manualStep: gap.manualStep, growsUpTo: min(gap.cap, gap.manualMax))
    case .after:
      .init(
        start: after.start, step: after.step, target: after.target,
        manualMax: after.manualMax, manualStep: after.manualStep,
        growsUpTo: min(gap.cap, after.manualMax))
    }
  }
}
