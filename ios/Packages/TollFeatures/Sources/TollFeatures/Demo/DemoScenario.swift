#if DEBUG
  import SwiftUI
  import TollCore
  import TollData
  import TollScreenTime
  import TollUI

  /// Debug builds open straight into a screen with `-TollDemo <scenario>` (docs/renders.md). Release
  /// builds contain none of this.
  enum DemoScenario: String, CaseIterable {
    case empty, welcome, blocklist, ready
    /// Onboarding fitted to sleep (#144): Fit Dusk to your sleep; your sleep found in Health, with
    /// weekends apart, asked, and asked after Health had too few nights; the time around it, as
    /// recommended and with the side after switched off; and Ready after Health.
    case fit
    case sleepFound = "setup-sleep-found"
    case sleepFoundWeekends = "setup-sleep-weekends"
    case sleepAsk = "setup-sleep-ask"
    case around = "setup-around"
    case aroundOff = "setup-around-off"
    case sleepNone = "setup-sleep-none"
    case readyHealth = "ready-health"
    /// Setup's home step (D153): where the phone is, filled in (While Using), and location off.
    case setupHome = "setup-home"
    case setupHomeOff = "setup-home-off"
    /// One-time flow #1 for people already using Dusk (#144): its card on Tonight, and its sheet on
    /// each step. Settings › Sleep, where sleep and both buffers change later.
    case homeFitCard = "home-fit-card"
    case fitSheet = "fit-sheet"
    case fitSheetSleep = "fit-sheet-sleep"
    case fitSheetAround = "fit-sheet-around"
    /// The same step for someone whose weeks fitted their targets (#145).
    case fitSheetFitted = "fit-sheet-around-fitted"
    case settingsSleep = "settings-sleep"
    /// Personal timing (#171, `DemoTiming`): its card on Tonight and its sheet, Tonight with this
    /// week's start held earlier, and Settings › Sleep's switch with Health chosen, off and on.
    case homeTimingCard = "home-timing-card"
    case timingSheet = "timing-sheet"
    case homeTimingHeld = "home-timing-held"
    /// The week's start just drawn, said on Tonight with its time, its nights and why (D135).
    case homeTimingWeek = "home-timing-week"
    case settingsSleepTimingOff = "settings-sleep-timing-off"
    case settingsSleepTimingOn = "settings-sleep-timing-on"
    /// The sleep model's insight (#189, `DemoInsight`): Tonight's week settled on it, and Your
    /// sleep asleep sooner, later, and still learning.
    case homeTimingSettled = "home-timing-settled"
    case sleepInsightSooner = "sleep-insight-sooner"
    case sleepInsightLater = "sleep-insight-later"
    case sleepLearning = "sleep-learning"
    /// Nights told apart (D138, `DemoNights`): one that didn't lock and one with no sleep in
    /// Health, on Your sleep's week and in last night's open card; and the helpers' sheet opened
    /// lying awake at 11:40 pm.
    case sleepNightsMarked = "sleep-nights-marked"
    case homeMorningMarked = "home-morning-marked"
    case homeAwake = "home-awake"
    /// Each side's small sheet: before sleep from onboarding, after waking from Settings › Sleep.
    case aroundBefore = "setup-around-before"
    case settingsSleepAfter = "settings-sleep-after"
    case screenTime = "screen-time"
    case screenTimeAllowed = "screen-time-allowed"
    case screenTimeDenied = "screen-time-denied"
    /// "Only when I'm home" (D68): a sheet over Tonight, home not set yet.
    case setHome = "set-home"
    case setHomeOff = "set-home-off"
    case setHomeLocation = "set-home-location"
    case setHomeAlways = "set-home-always"
    case setHomeLocationOff = "set-home-location-off"
    /// The map with home already set: "Use anywhere" under it (the audit).
    case setHomeSet = "set-home-set"
    /// iOS not asked yet: "Find my location" asks, not the map opening (D133).
    case setHomeAsk = "set-home-ask"
    case homeEvening = "home-evening"
    case homeBlocked = "home-blocked"
    case homeAway = "home-away"
    case homeFirstWeek = "home-first-week"
    case homeLastNight = "home-last-night"
    case homeWeek = "home-week"
    case homePaused = "home-paused"
    /// Off inside the night's hours: the card without its price (D133).
    case homePausedNight = "home-paused-night"
    case homeLocation = "home-location"
    /// Location turned off after home was set: the night keeps its set times (#284).
    case homeLocationOff = "home-location-off"
    case homeScreenTimeOff = "home-screen-time-off"
    /// The night came back from its record without its apps (#140).
    case homeRecovered = "home-recovered"
    /// The night's apps can't be read back on this phone (D133).
    case homeAppsLost = "home-apps-lost"
    /// A newer TestFlight build wrote the state file: this one only reads it (#140).
    case homeReadOnly = "home-read-only"
    case homeNoBlocks = "home-no-blocks"
    case homeMorning = "home-morning"
    /// Last night's card open in the band (founder, 25 Nov), on an ordinary and a landmark morning.
    case homeMorningOpen = "home-morning-open"
    case homeMorningLandmarkOpen = "home-morning-landmark-open"
    case homeMorningGap = "home-morning-gap"
    case homeMorningAway = "home-morning-away"
    /// Last night was due at home and never started, as when iOS dropped the schedules (D130).
    case homeMorningMissed = "home-morning-missed"
    /// The morning after the first night with home not set: the morning card and Tonight's card
    /// together, so a card's place beside the morning card can be seen.
    case homeMorningCard = "home-morning-card"
    /// Tonight's band (`TonightBand`): last night's row under the location note, under Monday's
    /// card on Tuesday, under a one-time flow's card, and open under the home card, which fades out.
    case homeMorningLocation = "home-morning-location"
    case homeMorningGapWeek = "home-morning-gap-week"
    case homeMorningFlow = "home-morning-flow"
    case homeMorningCardOpen = "home-morning-card-open"
    /// The hour before the lock: the heads-up offer waits for tomorrow; on Monday, Monday's card
    /// is the one card.
    case homeNightHour = "home-night-hour"
    case homeNightHourMonday = "home-night-hour-monday"
    /// A weekday at 11 am with Study on: Tonight's one quiet line about it (D68, #89), and Study and
    /// Gym on the day's strip (D75).
    case homeDay = "home-day"
    /// The strip's snippet open (D75): on the night in the evening, on Study at 11 am, and on last
    /// night at 8:10 am with its card already put away.
    case homeStripNight = "home-strip-night"
    case homeStripDay = "home-strip-day"
    case homeStripLastNight = "home-strip-last-night"
    /// The free-week pill's purchase sheet over Tonight (D75), and the hero while a pause is open.
    case homePillPurchase = "home-pill-purchase"
    case homePauseOpen = "home-pause-open"
    case sleepMonday = "sleep-monday"
    case sleepBest = "sleep-best"
    /// Your sky (D79) after 5, 7, 30 and 100 nights, the morning after the last; and Tonight's
    /// morning card on the 30th, a landmark.
    case sleepSky5 = "sleep-sky-5"
    case sleepSky7 = "sleep-sky-7"
    case sleepSky30 = "sleep-sky-30"
    case sleepSky100 = "sleep-sky-100"
    /// The empty sky; 30 nights in each light (evening, night, morning); the second pass at 180
    /// nights; Betelgeuse's night open in its popover; and every name shown, as a tap shows them.
    case sleepSky0 = "sleep-sky-0"
    case sleepSky180 = "sleep-sky-180"
    case sleepSkyStar = "sleep-sky-star"
    case sleepSkyNames = "sleep-sky-names"
    case sleepSkyEvening = "sleep-sky-evening"
    case sleepSkyNight = "sleep-sky-night"
    case sleepSkyMorning = "sleep-sky-morning"
    /// 100 nights in the evening and night lights (D150).
    case sleepSky100Evening = "sleep-sky-100-evening"
    case sleepSky100Night = "sleep-sky-100-night"
    case homeMorningLandmark = "home-morning-landmark"
    /// Your sleep's measures (#88, `DemoSleep`), and last night's card with Health's sleep and with
    /// the first morning's ask (#86).
    case sleepHealthImproving = "sleep-health-improving"
    case sleepHealthFlat = "sleep-health-flat"
    case sleepHealthNoisy = "sleep-health-noisy"
    case sleepDusk = "sleep-dusk"
    case sleepFew = "sleep-few"
    /// Apple Health chosen, with no sleep in it: no watch, or its access turned off (#284).
    case sleepHealthEmpty = "sleep-health-empty"
    case homeMorningAsleep = "home-morning-asleep"
    case homeMorningAsleepOpen = "home-morning-asleep-open"
    case homeMorningAskOpen = "home-morning-ask-open"
    /// The picture a landmark shares, at 30 nights, as the share sheet would send it.
    case skyShare = "sky-share"
    /// Home not set (D68): the first evening, then the card the morning after the first night.
    case homeAnywhere = "home-anywhere"
    case homeCard = "home-card"
    /// The heads-up card (#104): home set, the evening after the first night, iOS not asked yet.
    case homeHeadsUp = "home-heads-up"
    /// Its answer after "Turn on" (#160): on, and refused in iOS's prompt.
    case homeHeadsUpOn = "home-heads-up-on"
    case homeHeadsUpDenied = "home-heads-up-denied"
    /// "Not now" on the heads-up's offer a moment ago (D137): the note in the card's place.
    case homeNotNow = "home-not-now"
    /// Notifications turned off in iOS Settings later, the heads-up still on (D133).
    case homeHeadsUpRefused = "home-heads-up-refused"
    /// The gap before bed (D76): Monday evening after it grew from 15 to 30, and the one offer to an
    /// install from before it.
    case homeGapWeek = "home-gap-week"
    /// Monday's card when the week's start is held too: the lock's minutes, then why (D135).
    case homeGapWeekTiming = "home-gap-week-timing"
    case homeGapOffer = "home-gap-offer"
    /// Before bed's helpers (D80), at 10:15 pm in a 30-minute gap: Tonight's capsule, its one card,
    /// the sheet's choices and each page (the tone shown playing, silently), and Settings › Before
    /// bed with their switch.
    case homeBeforeBed = "home-before-bed"
    case homeBeforeBedCard = "home-before-bed-card"
    case beforeBed = "before-bed"
    case beforeBedList = "before-bed-list"
    case beforeBedBreathe = "before-bed-breathe"
    case beforeBedWords = "before-bed-words"
    /// D140: the breathing page without sound, the night's apps with Always open, and Settings'
    /// sheet of what stays open at night.
    case beforeBedBreatheSilent = "before-bed-breathe-silent"
    case blockNightApps = "block-night-apps"
    case settingsStaysOpen = "settings-stays-open"
    /// Turning Dusk off (D141, `DemoTurnOff`): Settings' sheet of lengths in the evening; the row
    /// at 11:40 pm with the night locked, saying when; and Tonight off for a week and until turned
    /// on.
    case settingsTurnOff = "settings-turn-off"
    case settingsTurnOffLocked = "settings-turn-off-locked"
    /// The free nights' skips (D146): the sheet with A week chosen and three skips left, and
    /// Tonight off once they're used up.
    case settingsTurnOffSkips = "settings-turn-off-skips"
    case homeOffSkipsUsed = "home-off-skips-used"
    /// D147: Settings with "Keep a copy of your nights" turned off (`settings` shows it on).
    case settingsKeepNightsOff = "settings-keep-nights-off"
    case homeOffWeek = "home-off-week"
    case homeOffIndefinite = "home-off-indefinite"
    /// D142: editing an Evening block whose hours run into the night's, two of its apps on both.
    case blockEditShared = "block-edit-shared"
    case purchase, settings, insights
    case settingsAnywhere = "settings-anywhere"
    /// Settings with notifications denied: the heads-up row leaves for iOS Settings (#104).
    case settingsHeadsUpDenied = "settings-heads-up-denied"
    /// Home set, location While Using: the Location row leaves for iOS Settings (the audit).
    case settingsWhileUsing = "settings-while-using"
    /// Settings' How it works sheet, its lines built from the config (#52, #127).
    case settingsHowItWorks = "settings-how-it-works"
    /// Settings' Sleep help sheet (D134).
    case settingsSleepHelp = "settings-sleep-help"
    case purchasePending = "purchase-pending"
    case purchaseFailed = "purchase-failed"
    /// The App Store gave no purchase to buy: offline, or not set up in App Store Connect.
    case purchaseUnanswered = "purchase-unanswered"
    /// A transaction that couldn't be verified (#202).
    case purchaseUnconfirmed = "purchase-unconfirmed"
    case purchaseRestoreNone = "purchase-restore-none"
    /// A restore the App Store didn't answer (#201): on the purchase sheet, and over Settings.
    case purchaseRestoreUnanswered = "purchase-restore-unanswered"
    case settingsRestoreUnanswered = "settings-restore-unanswered"
    case purchaseDone = "purchase-done"
    /// The choice (D163, `DemoPlans`): Legacy Edition chosen (Monthly is the default, D164); a subscriber buying Legacy Edition, warned
    /// that Monthly stays on, and its bought page; Settings subscribed, and with both; Tonight in
    /// Apple's billing grace, and Off once Monthly ended, in billing retry and unchecked.
    case purchaseLegacy = "purchase-legacy"
    case purchaseSubscriber = "purchase-subscriber"
    case purchaseDoneBeside = "purchase-done-beside"
    case settingsMonthly = "settings-monthly"
    case settingsBoth = "settings-both"
    case homeBilling = "home-billing"
    case homeLapsed = "home-lapsed"
    case homeBillingOff = "home-billing-off"
    case homeUnchecked = "home-unchecked"
    case blocks
    /// Blocks on a weekday at 11 am, Study on (#89).
    case blocksDay = "blocks-day"
    /// Four other blocks fold into one row (#110): in the evening, and at 11 am with Study on,
    /// when the row opens by itself.
    case blocksMany = "blocks-many"
    case blocksManyDay = "blocks-many-day"
    /// New block: the kinds, then (`-gym`) Gym picked with its hours and no apps yet (#89).
    case blockNew = "block-new"
    case blockNewGym = "block-new-gym"
    case blockEdit = "block-edit"
    /// Editing Study while it's on, and editing the night (#89).
    case blockEditOn = "block-edit-on"
    case blockNight = "block-night"
    /// Study's place picker, and its delete sheet (#141).
    case blockPlace = "block-place"
    case blockDelete = "block-delete"
    /// Study switched off (#161): on Blocks, and in its editor on a weekday at 11 am, inside its
    /// hours, where turning it on waits for the next start.
    case blocksOff = "blocks-off"
    case blockEditOff = "block-edit-off"
    case doorChoosing = "door-choosing"
    case doorWaiting = "door-waiting"
    case doorOpen = "door-open"
    case doorNone = "door-none"
    /// Each block's own pauses (D136, `DemoPauses`): Study's pause open at 11 am, its line saying
    /// so; the sheet asked for Study at 11 am; at night with Late on too, the chips; and the night
    /// set to none, under its sheet.
    case homeDayPaused = "home-day-paused"
    case doorStudy = "door-study"
    case doorChoose = "door-choose"
    case doorNoPauses = "door-no-pauses"
    /// States no scenario showed (#129, #141); `DemoPolish.swift` builds them.
    case doorOpenUsed = "door-open-used"
    case homePauseWaiting = "home-pause-waiting"
    case homeHeldHome = "home-held-home"
    case homeBlockedAnywhere = "home-blocked-anywhere"
    case sleepAfterTrial = "sleep-after-trial"
    case settingsScreenTimeOff = "settings-screen-time-off"
    case settingsLog = "settings-log"
    /// Dusk for someone coming back (D165): free nights started on this phone 3 days ago, and
    /// Legacy Edition bought. Both read Continue.
    case welcomeRunning = "welcome-running"
    case welcomeBought = "welcome-bought"
    /// The deal (D165), opened by Dusk's button: fresh (`deal-no-price` before StoreKit answers),
    /// with the free nights used 30 days ago, and Buy now answered with Ask to Buy waiting and with
    /// no answer, said on the purchase sheet's page over the deal (D133).
    case deal
    case dealUsed = "deal-used"
    case dealBuyPending = "deal-buy-pending"
    case dealBuyUnanswered = "deal-buy-unanswered"
    /// Dawn (D123, `DemoDawn`): its offer and answer, Start dawn locked and in the gap, last
    /// night's stopped line, Settings › Dawn and on an LCD phone, See it, the start sheet charging,
    /// unplugged and too low, and the Dawn screen dark, tapped, 10 and 20 minutes into the rise,
    /// and in the morning.
    case homeDawnOffer = "home-dawn-offer"
    case homeDawnOn = "home-dawn-on"
    case homeBlockedDawn = "home-blocked-dawn"
    case homeBeforeBedDawn = "home-before-bed-dawn"
    case homeMorningDawnStopped = "home-morning-dawn-stopped"
    case settingsDawn = "settings-dawn"
    case settingsDawnLCD = "settings-dawn-lcd"
    case dawnPreview = "dawn-preview"
    case dawnStart = "dawn-start"
    case dawnStartUnplugged = "dawn-start-unplugged"
    case dawnStartLow = "dawn-start-low"
    case dawnDark = "dawn-dark"
    case dawnTapped = "dawn-tapped"
    case dawnRise10 = "dawn-rise-10"
    case dawnRise20 = "dawn-rise-20"
    case dawnRise20Tapped = "dawn-rise-20-tapped"
    case dawnMorning = "dawn-morning"
    /// The same, tapped and in the morning, on a stand on its side (#207).
    case dawnTappedSide = "dawn-tapped-side"
    case dawnMorningSide = "dawn-morning-side"
    /// Tonight's sky (D144, `DemoHomeSky`) after 1, 7, 30 and 100 nights, by day (1 pm),
    /// in the evening (7:55 pm) and at night, locked (11:40 pm).
    case homeSky1Day = "home-sky-1-day"
    case homeSky1Evening = "home-sky-1-evening"
    case homeSky1Night = "home-sky-1-night"
    case homeSky7Day = "home-sky-7-day"
    case homeSky7Evening = "home-sky-7-evening"
    case homeSky7Night = "home-sky-7-night"
    case homeSky30Day = "home-sky-30-day"
    case homeSky30Evening = "home-sky-30-evening"
    case homeSky30Night = "home-sky-30-night"
    case homeSky100Day = "home-sky-100-day"
    case homeSky100Evening = "home-sky-100-evening"
    case homeSky100Night = "home-sky-100-night"
    /// The morning light (5:40 am), at 30 nights (D145).
    case homeSky30Morning = "home-sky-30-morning"

    static var current: DemoScenario? { named.flatMap(Self.init(rawValue:)) }

    /// `-TollWordless YES`: the wordless test's renders (docs/design.md §5).
    static var wordless: Bool { UserDefaults.standard.bool(forKey: "TollWordless") }

    var setupPath: [SetupModel.Step]? {
      let around: [SetupModel.Step] = [.fit, .sleep, .around]
      switch self {
      case .welcome, .welcomeRunning, .welcomeBought, .deal, .dealUsed, .dealBuyPending,
        .dealBuyUnanswered:
        return []
      case .fit: return [.fit]
      case .sleepFound, .sleepFoundWeekends, .sleepAsk, .sleepNone: return [.fit, .sleep]
      case .around, .aroundOff, .aroundBefore: return around
      case .screenTime, .screenTimeAllowed, .screenTimeDenied: return around + [.screenTime]
      case .blocklist: return around + [.screenTime, .blocklist]
      case .setupHome, .setupHomeOff: return around + [.screenTime, .blocklist, .home]
      case .ready, .readyHealth: return around + [.screenTime, .blocklist, .home, .ready]
      default: return nil
      }
    }

    /// The set-home sheet's screens under the map.
    var setHomePath: [SetHomeModel.Step]? {
      switch self {
      case .setHome, .setHomeOff, .setHomeSet, .setHomeAsk: []
      case .setHomeLocation: [.location]
      case .setHomeAlways: [.location, .always]
      case .setHomeLocationOff: [.location, .locationOff]
      default: nil
      }
    }

    /// Home not set yet (D68): onboarding's Sleep block has no place.
    var homeNotSet: Bool {
      (setHomePath != nil && self != .setHomeSet)
        || [
          .homeAnywhere, .homeCard, .homeMorningCard, .homeMorningCardOpen, .settingsAnywhere,
          .homeBlockedAnywhere,
        ]
        .contains(self)
    }

    /// The simulator cannot grant Family Controls or answer the location prompt; each screen past
    /// them assumes the answers its board shows. Onboarding never asks for location (D68).
    var screenTime: ScreenTimeAuthorization.State? {
      switch self {
      case .blocklist, .ready, .readyHealth, .screenTimeAllowed, .setupHome, .setupHomeOff:
        .approved
      case .screenTimeDenied, .homeScreenTimeOff, .settingsScreenTimeOff: .denied
      // Every screen after setup assumes what its board shows: everything working.
      default: isHome ? .approved : nil
      }
    }

    var location: LocationAccess.State? {
      switch self {
      case .setHome, .setHomeLocation, .setHomeAlways, .homeLocation, .setHomeSet,
        .settingsWhileUsing, .homeMorningLocation, .setupHome:
        .whileUsing
      case .setHomeOff, .setupHomeOff, .homeLocationOff: .denied
      case .setHomeLocationOff: .approximate
      case .homeAnywhere, .homeCard, .homeMorningCard, .homeMorningCardOpen, .settingsAnywhere,
        .homeBlockedAnywhere, .setHomeAsk:
        .notDetermined
      default: isHome ? .always : nil
      }
    }
    /// Every screen after setup assumes the heads-up is allowed, unless it shows the asking.
    var notifications: NotificationPermission? {
      switch self {
      case .homeHeadsUp, .homeNightHour, .homeNightHourMonday: .notAsked
      case .settingsHeadsUpDenied, .homeHeadsUpDenied, .homeHeadsUpRefused: .denied
      default: isHome ? .allowed : nil
      }
    }
    var isDoor: Bool { rawValue.hasPrefix("door") }
    /// The tab the screen is on (D63).
    var tab: DuskTab {
      switch self {
      case _ where self == .insights || rawValue.hasPrefix("sleep-"): .sleep
      case _ where rawValue.hasPrefix("block") && self != .blocklist:
        .blocks
      default: .tonight
      }
    }
    /// The kind a new-block scenario shows already picked.
    var newBlockKind: Block.Kind? { self == .blockNewGym ? .gym : nil }
    /// Weekday scenarios at 11 am, with Study on.
    var isDay: Bool {
      [
        .homeDay, .homeStripDay, .blocksDay, .blocksManyDay, .blockEditOn, .blockEditOff,
        .homeDayPaused, .doorStudy,
      ].contains(self)
    }
    /// The segment whose snippet the strip opens on (D75): a block, or last night.
    var snippet: String? {
      switch self {
      case .homeStripNight: "sleep"
      case .homeStripDay: "study"
      case .homeStripLastNight: "lastNight"
      default: nil
      }
    }
    /// Screens pushed on the tab's stack, with the screens under them.
    var routes: [HomeRoute] {
      switch self {
      case .settings, .settingsAnywhere, .settingsHeadsUpDenied, .settingsWhileUsing,
        .settingsScreenTimeOff, .settingsHowItWorks, .settingsSleepHelp,
        .settingsRestoreUnanswered, .settingsStaysOpen, .settingsTurnOff, .settingsTurnOffLocked,
        .settingsTurnOffSkips, .settingsKeepNightsOff, .settingsMonthly, .settingsBoth:
        [.settings]
      case .settingsSleep, .settingsSleepAfter, .settingsSleepTimingOff, .settingsSleepTimingOn:
        [.settings, .sleep]
      case .settingsLog: [.settings, .log]
      case .settingsDawn, .settingsDawnLCD: [.settings, .dawn]
      case .dawnPreview: [.settings, .dawn, .dawnPreview]
      case .blockNew, .blockNewGym: [.block(nil)]
      case .blockEdit, .blockEditOn, .blockPlace, .blockDelete, .blockEditOff:
        [.block(BlockID("study"))]
      case .blockNight, .blockNightApps: [.block(BlockID("sleep"))]
      case .blockEditShared: [.block(DemoFixture.evening)]
      default: []
      }
    }
    /// The door and the purchase are sheets over Tonight.
    var presentsSheet: Bool {
      isDoor || rawValue.hasPrefix("purchase") || setHomePath != nil || helperSheet
        || fitSheetPath != nil || self == .settingsHowItWorks || self == .timingSheet
        || dawnSheet || self == .settingsRestoreUnanswered || self == .settingsSleepHelp
        || self == .homeAwake || self == .settingsStaysOpen || self == .settingsTurnOff
        || self == .settingsTurnOffSkips
    }
    var isHome: Bool {
      rawValue.hasPrefix("home-") || rawValue.hasPrefix("sleep-") || rawValue.hasPrefix("block")
        || isDoor || rawValue.hasPrefix("purchase") || rawValue.hasPrefix("settings")
        || setHomePath != nil || self == .insights || helperSheet || fitSheetPath != nil
        || self == .timingSheet || rawValue.hasPrefix("dawn-")
    }
  }

  struct DemoRoot: View {
    let app: AppModel
    let scenario: DemoScenario

    var body: some View {
      Group {
        if let path = scenario.setupPath, app.state.setupFinishedAt == nil {
          DemoSetup(app: app, path: path)
        } else if scenario.setupPath != nil {
          // Done on a setup demo goes on into the tabs, on the state it made, as the app does (D156).
          LiveHome(model: app)
        } else if scenario == .skyShare, let landmark = DemoClock.poster() {
          SkyPoster(landmark: landmark)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black)
            .ignoresSafeArea()
        } else if scenario.dawnScreen {
          DemoDawnScreen(app: app, scenario: scenario)
        } else if scenario.isHome {
          DemoHome(app: app, scenario: scenario)
        } else {
          TollColor.bg.ignoresSafeArea()
        }
      }
      .environment(\.tollWordless, DemoScenario.wordless)
      .modifier(DemoPull(pulled: DemoScenario.pulled, pulling: DemoScenario.pulling))
    }
  }
#endif
