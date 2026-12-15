@preconcurrency import FamilyControls
import Foundation
import Observation
import TollCore
import TollData
import TollScreenTime
import UIKit

/// The presentation layer's one door into the app (docs/architecture.md): it sends commands through
/// the coordinator, the same path the extensions take, and publishes the resulting state for screens to
/// read. Screens never touch adapters or rules.
@MainActor
@Observable
public final class AppModel {
  public private(set) var state = DuskState()
  public private(set) var log: [Transition] = []
  /// Every recorded night (D62), so Your sleep's counts outlive the log's trimming (#103).
  public internal(set) var history: [PastNight] = []
  /// What the sleep model says (#189): its usable nights and its insight, if it shows one. Nil
  /// until read.
  public internal(set) var sleepModel: ModelReading?
  public private(set) var screenTime = ScreenTimeAuthorization.State.notDetermined
  public private(set) var location = LocationAccess.State.notDetermined
  /// iOS has shown its one Always prompt (D153); after it, only Settings changes location.
  var alwaysAsked = false
  /// iOS's answer for the heads-up (D68); nil until read, and nothing is scheduled or offered before.
  public internal(set) var notifications: NotificationPermission?
  /// Tonight's heads-up offer was just answered with "Turn on" (#160): in memory only, so its
  /// answer shows once, until "OK" or the app goes to the background.
  var headsUpTurnedOn = false
  /// Dawn (D123), held by the app alone: its screen is up; its offer's "Turn on" was just tapped
  /// (shown once, like the heads-up's); the reminder at bed was tapped, so the start sheet opens.
  var dawnRunning = false
  var dawnTurnedOn = false
  var dawnAsked = false
  /// "Not now" was just tapped on one of Tonight's offers (D137): in memory only, so its note shows
  /// once, until it fades or the person leaves Tonight.
  var notNowNote = false
  public let config = TollConfig.defaults
  /// The App Store's localized prices once it answers (D34, D163); each nil until then, and
  /// screens say "one purchase" or "monthly" rather than a number of their own.
  public internal(set) var prices = StorePrices()
  /// Testing only: each time buying or restoring didn't finish, newest first (`StoreLog`).
  public internal(set) var storeNotes: [StoreNote] = []
  /// The last command the coordinator refused, for the screen that sent it.
  public private(set) var lastError: CommandError?
  @ObservationIgnored let locationAccess = LocationAccess()
  @ObservationIgnored let coordinator = Coordinator.live()
  @ObservationIgnored private var started = false
  /// The place watch is open (`watchPlaces`).
  @ObservationIgnored var watchingPlaces = false
  /// A renewal of the places is under way, and the renewals finished (`renewPlacesIfDue`).
  @ObservationIgnored var renewingPlaces = false
  @ObservationIgnored var placesRenewal = 0
  /// What was last handed to iOS, so only a change reschedules; nil reschedules on the next sync.
  @ObservationIgnored var scheduledHeadsUps: [HeadsUp]?
  @ObservationIgnored var scheduledDawn: [DawnReminder]?
  @ObservationIgnored var scheduledNotices: [LocalNotice]?
  /// The night log's last write, so the next waits for it.
  @ObservationIgnored private var recording: Task<Void, Never>?
  /// When the launch woke the engine, and whether that wake read the state file with the phone's
  /// files open; the first foreground reads it once (`LaunchWake`).
  @ObservationIgnored private var launchWoke: (at: ContinuousClock.Instant, read: Bool)?
  /// The last `send` read the state file: before the first unlock it can't.
  @ObservationIgnored private var lastWakeRead = false
  /// The one-time flow due at the last foreground (`Flows`): "Fit Dusk to your sleep" (#144).
  public internal(set) var dueFlow: String?
  /// Whether Dusk keeps its copy of the nights in the Keychain (D147); nil until the Keychain
  /// answers.
  public internal(set) var keepsNights: Bool?
  /// The state file is a newer build's, which this one only reads (`DuskState.minReader`).
  public private(set) var readOnly = false
  /// Low Power Mode is on: Tonight's nebula holds still (D145).
  public private(set) var lowPower = false

  public init() {
    // Read now, so Home's first frame doesn't claim Screen Time is off (#45).
    screenTime = ScreenTimeAuthorization.state
    locationAccess.onChange = { [weak self] in self?.readPermissions() }
    LowPower.shared.watch { [weak self] on in self?.lowPower = on }
  }

  /// Called from `didFinishLaunching`, which also runs for a background relaunch by a region event:
  /// the place watch must be open before that event is delivered.
  public func start() {
    guard !started else { return }
    started = true
    readKeeping()
    #if DEBUG
      // Demo launches render screens; opening location would put a prompt over them. Their state is
      // in place before the first frame, so a sheet or pushed screen never shows an empty app (#73).
      if let demo = DemoScenario.current {
        ScreenTimeAuthorization.simulated = demo.screenTime
        LocationAccess.simulated = demo.location
        NotificationAdapter.simulated = demo.notifications
        DawnDevice.simulatedPower = demo.dawnPower
        DawnDevice.simulatedModel = demo.dawnModel
        screenTime = ScreenTimeAuthorization.state
        location = locationAccess.state
        notifications = demo.notifications
        if demo.isHome {
          let fixture = DemoFixture(scenario: demo, now: DemoClock.now(for: demo))
          state = fixture.state
          log = fixture.log.reversed()
          history = fixture.history
        }
        state.trial.purchased = state.trial.purchased || demo == .welcomeBought
        prices = DemoScenario.storePrices
        storeNotes = demo.storeNotes(now: DemoClock.now(for: demo))
        return
      }
    #endif
    // Off the main thread: Toll's store, files and schedule names aren't Dusk's, so nothing set
    // meanwhile is touched, and two daemon round trips and two Keychain deletes, at every launch,
    // stay out of the first frame (D158).
    Task.detached(priority: .utility) { Self.clearTollLeftovers() }
    // Before launching finishes, so a tap on Dawn's reminder that launched the app still lands.
    NotificationTaps.shared.onDawn = { [weak self] in self?.dawnAsked = true }
    NotificationTaps.shared.listen()
    // Before the first frame, so Tonight's reason and Your sleep's insight don't change under the
    // eye when the model's refresh lands.
    sleepModel = ModelStore().reading()
    watchPlaces()
    Task {
      await Purchase.watch { [weak self] reading in await self?.apply(reading) }
    }
    // Every launch, a relaunch by a region event too: Monthly renews without Dusk opening, and the
    // extensions go by the copy the app keeps (D163).
    Task { apply(await Purchase.read()) }
    readPrices()
    storeNotes = StoreLog().read()
    send(.launch, TrialClock().settle().map { [.trialStart($0)] } ?? [])
    launchWoke = (.now, lastWakeRead && UIApplication.shared.isProtectedDataAvailable)
    // A region event can launch the app in the background, with no foreground to read iOS's
    // answer: without it, leaving or reaching home couldn't plan the heads-up again (D132).
    Task { await readNotifications() }
    countApps()
  }

  public func foreground() {
    #if DEBUG
      // A demo launch shows a state it built; reading the store would replace it.
      if DemoScenario.current != nil { return }
    #endif
    // The launch's wake just did this, and handed iOS its plan (D158).
    let repeated = LaunchWake.repeats(
      secondsSinceLaunch: launchWoke.map { Self.seconds(ContinuousClock.now - $0.at) },
      launchRead: launchWoke?.read == true, config: config)
    launchWoke = nil
    if !repeated {
      // Opening the app always hands iOS a fresh plan (#104).
      scheduledHeadsUps = nil
      scheduledDawn = nil
      scheduledNotices = nil
    }
    readPermissions()
    if !repeated {
      // iCloud Keychain may have brought an earlier start from another phone since (D78).
      send(.foreground, TrialClock().settle().map { [.trialStart($0)] } ?? [])
      readKeeping()
    }
    closeDawnLeftOpen()
    recordNights()
    // Offline at launch, the prices are asked for again until the App Store answers.
    if !prices.complete { readPrices() }
    dueFlow =
      Flows.due(
        state, now: Date(), calendar: .current, config: config, history: history)?.id
    Task {
      apply(await Purchase.read())
      guard watchingPlaces else { return }
      // A region event can land while nothing was listening, such as before the first unlock after a
      // restart; the monitor's last word fills that in.
      await renewPlacesIfDue()
      await refillPlaces()
    }
  }

  private static func seconds(_ duration: Duration) -> Double {
    Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
  }

  /// One record per ended Sleep night into the night log, so the nights outlive the transition
  /// log's trimming (#51), then the trim, never before (#140); then the person's model state moves
  /// on by those nights, or is rebuilt for a new artifact. Off the main thread, one run at a time.
  func recordNights() {
    history = NightLog().past(calendar: .current)
    let state = state
    let config = config
    let previous = recording
    recording = Task.detached(priority: .utility) { [weak self] in
      await previous?.value
      NightKeeper().keep(
        state, model: ModelStore.stamp, now: Date(), calendar: .current, config: config)
      // Dusk's own record of the nights, kept through a reinstall and on a new phone, and the
      // nights it holds that this phone's log doesn't (D143).
      NightLedgerStore().sync(now: Date(), calendar: .current, config: config)
      let reading = ModelStore().refresh().flatMap { ModelStore.reading(of: $0) }
      let past = NightLog().past(calendar: .current)
      await self?.show(history: past, model: reading)
      // Health's sleep for the nights just recorded, once a watch has synced it (#144).
      await self?.correctNightsFromHealth()
      // Then personal timing's start, from a model that has seen those nights (D99).
      await self?.chooseStart()
    }
  }

  private func show(history: [PastNight], model: ModelReading?) {
    self.history = history
    // A cache that couldn't be had keeps what was read before.
    if let model { sleepModel = model }
  }

  /// Every change goes through here.
  @discardableResult
  func send(_ cause: ReconcileCause, _ commands: [Command] = []) -> CommandError? {
    #if DEBUG
      // A demo shows a state it built; reconciling against the real store would replace it. Setup's
      // demos apply Done in memory, so Ready can go on into Tonight on a film (D156).
      if let demo = DemoScenario.current {
        if demo.setupPath != nil { demoApply(cause, commands) }
        return nil
      }
    #endif
    let outcome = coordinator.wake(cause, commands)
    lastWakeRead = outcome.access != nil
    // Unread: the file couldn't be opened, so nothing ran; what's on screen stays.
    guard outcome.access != nil else { return nil }
    readOnly = outcome.access == .readOnly
    state = outcome.state
    lastError = outcome.error
    // The whole log: a week of Sleep nights must survive many windows and taps (#44).
    log = TransitionLog().read()
    if watchingPlaces {
      let places = outcome.effects.places
      Task { await PlaceMonitor.shared.sync(places) }
    }
    // Every change that could move the night passes here: hours, a held edit applying, entitlement.
    syncHeadsUp()
    return outcome.error
  }

  #if DEBUG
    /// The commands on the state in memory, with no store: what Done would make of it.
    private func demoApply(_ cause: ReconcileCause, _ commands: [Command]) {
      var next = state
      for command in commands {
        Engine.apply(command, to: &next, now: now, calendar: .current, config: config)
      }
      // The simulator has no app tokens, so the night counts the apps a person would have chosen.
      if let night = next.blocks.firstIndex(where: \.isSleep), next.blocks[night].appCount == 0 {
        next.blocks[night].appCount = 4
      }
      Engine.reconcile(
        &next, wall: now, monotonic: nil, calendar: .current, cause: cause, config: config)
      state = next
    }
  #endif

  /// Reads what the extensions wrote, without reconciling.
  func refresh() {
    #if DEBUG
      if DemoScenario.current != nil { return }
    #endif
    guard let latest = DuskStore().loadIfReadable() else { return }
    guard latest != state else { return }
    state = latest
    // The monitor applies a held edit when the night ends; the heads-up follows the new hours.
    syncHeadsUp()
  }

  // MARK: Permissions

  public func requestScreenTime() async {
    screenTime = await ScreenTimeAuthorization.request()
  }

  public func readPermissions() {
    screenTime = ScreenTimeAuthorization.state
    // Recorded in the shared state, so every log line after it, the monitor's too, says whether
    // anything could block (#60). Before setup there's nothing to record.
    let allowed = screenTime == .approved
    if state.setupFinishedAt != nil, state.screenTimeAllowed != allowed {
      send(.permission, [.screenTime(allowed)])
    }
    location = locationAccess.state
    alwaysAsked = locationAccess.alwaysAsked
    watchPlaces()
    if let mode = Self.locationMode(location), mode != state.location {
      send(.permission, [.location(mode)])
    }
    // Always given after being short of it (D153), now or before a launch that didn't finish it.
    Task { await renewPlacesIfDue() }
    Task { await readNotifications() }
  }

  // MARK: Upgrades

  /// Decisions D28: an upgrade from Toll must not keep Toll's shields, schedules or data.
  nonisolated private static func clearTollLeftovers() {
    TollLeftovers.clear()
    Keychain().removeTollItems()
    let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
    for folder in support {
      for name in ["toll.sqlite", "toll.sqlite-wal", "toll.sqlite-shm"] {
        try? FileManager.default.removeItem(at: folder.appending(path: name))
      }
    }
  }

  /// A block migrated from step 2 has no app counts: only the Screen Time adapter can open its apps.
  private func countApps() {
    let uncounted = state.blocks.filter {
      $0.apps != nil && $0.appCount == 0 && $0.categoryCount == 0
    }
    guard !uncounted.isEmpty else { return }
    send(.edit, uncounted.map { .saveBlock(Blocklist.counted($0)) })
  }
}
