import Foundation
import TollCore
import TollData
import TollScreenTime
import TollUI

/// What screens ask for. Each is one command, or a few, through `send`.
extension AppModel {
  /// The time screens read. Demo launches pin it (docs/renders.md), so a render shows the state its
  /// fixture built, whatever the runner's clock says.
  var now: Date {
    #if DEBUG
      if let demo = DemoScenario.current { return DemoClock.now(for: demo) }
    #endif
    return Date()
  }

  /// The hour's light on Tonight's sky now, which Ready and the first Tonight share (D156).
  var skyLight: TonightSky.Light {
    TonightSky.Light(at: now, calendar: .current, config: config)
  }

  // MARK: Setup and blocks

  /// Setup's Done: the night, home as answered on its step (D153), the buffers, the free nights.
  func finishSetup(sleep: Block, home: HomeAnswer, fit: Fit? = nil) {
    let trialStart = TrialClock().begin(now: now)
    send(
      .edit,
      [
        .finishSetup(
          sleep: Blocklist.counted(sleep), home: home.place, trialStart: trialStart, fit: fit)
      ] + home.commands)
    #if DEBUG
      if DemoScenario.current != nil { return }
    #endif
    // Nights kept from before a reinstall get Health's sleep now, if it was chosen (D143).
    recordNights()
  }

  /// Sleep and both buffers, from the one-time flow or Settings › Sleep (#144). Held while the
  /// night is on (B-3).
  @discardableResult
  func fit(_ fit: Fit) -> CommandError? {
    send(.edit, [.fit(fit)])
  }

  /// One side's buffer from Settings › Sleep: growing toward a target, or fixed.
  func setBuffer(_ side: Gap.Side, _ setting: Gap.Setting, target: Int?) {
    send(.edit, [.buffer(side, setting, target: target)])
  }

  /// How a one-time flow went (`Flows`): shown, answered with the person's commands (their fit,
  /// personal timing on), or not now.
  func flow(_ id: String, _ outcome: FlowRecord.Outcome, commands: [Command] = []) {
    guard let flow = Flows.registry.first(where: { $0.id == id }) else { return }
    send(.edit, commands + [.flow(id: id, version: flow.version, outcome)])
    if outcome != .shown { dueFlow = nil }
    // "Not now" is final (D137): the note says Settings keeps it.
    if outcome == .notNow { notNowNote = true }
  }

  /// "Only when I'm home" (D68): Home saved and the night waiting for it, held while a night is on.
  func setHome(_ home: Place) {
    send(.edit, [.setHome(home)])
  }

  /// Tonight's location note's link (D153): iOS's one Always prompt, or iOS Settings.
  var locationLink: LocationLink {
    .choose(
      whileUsing: location == .whileUsing, alwaysAsked: alwaysAsked, locked: state.isBlocking)
  }

  var asksAlways: Bool { locationLink == .chooseAlways }

  /// The note's link, whichever it is.
  func fixLocation() {
    switch locationLink {
    case .chooseAlways: askAlways()
    case .settings: openSystemSettings()
    }
  }

  /// iOS's one Always prompt; its answer comes back through `readPermissions`.
  func askAlways() {
    locationAccess.requestAlways()
    alwaysAsked = true
  }

  /// A region event, taken unless it's from before Always while the renewal is due (D153).
  func heard(_ place: PlaceID, _ presence: Presence) {
    guard PlaceRefill.accepts(presence, state: state, now: Date()) else { return }
    send(presence.isInside ? .arrived : .left, [.presence(place, presence)])
  }

  /// The way back: the night runs on its hours wherever the phone is; home stays saved.
  func useAnywhere() {
    send(.edit, [.useAnywhere])
  }

  /// A Tonight card put away for good (#102). An offer's "Not now" leaves a note in its place that
  /// says Settings keeps it (D137).
  func dismiss(_ card: TonightCard, notNow: Bool = true) {
    send(.edit, [.dismissCard(card)])
    if notNow, card.isOffer { notNowNote = true }
  }

  /// A confirmation or the note after "Not now" has faded, or Tonight was left (D137): it's done.
  func faded(_ item: TonightBand.Item) {
    switch item {
    case .headsUpOn: headsUpTurnedOn = false
    case .dawnOn: dawnTurnedOn = false
    case .notNowNote: notNowNote = false
    default: break
    }
  }

  /// Last night's card put away for this morning; the strip still opens it.
  func putAwayLastNight(_ night: Date) {
    send(.edit, [.putAwayLastNight(night)])
  }

  /// A block as the user last chose it: a held edit if one waits (B-3), else what is in force.
  func draft(_ id: BlockID) -> Block? {
    if case .save(let block) = state.pending[id] { return block }
    return state.block(id)
  }

  var sleepDraft: Block? { state.sleepBlock.flatMap { draft($0.id) } }

  /// A place as the user last chose it.
  func draftPlace(_ id: PlaceID?) -> Place? {
    guard let id else { return nil }
    return state.pendingPlaces[id] ?? state.place(id)
  }

  @discardableResult
  func save(_ block: Block) -> CommandError? {
    send(.edit, [.saveBlock(Blocklist.counted(block))])
  }

  @discardableResult
  func save(_ place: Place) -> CommandError? {
    send(.edit, [.savePlace(place)])
  }

  @discardableResult
  func delete(_ block: BlockID) -> CommandError? {
    send(.edit, [.deleteBlock(block)])
  }

  // MARK: Pause (the spec's door, D67)

  /// Opens the pause sheet: "Use a pause" was tapped on the block screen in the last two minutes,
  /// or a pause is under way.
  var showsDoor: Bool {
    guard state.isBlocking else { return false }
    if state.door != nil { return true }
    guard let asked = state.doorAskedAt else { return false }
    return Date().timeIntervalSince(asked) < 120
  }

  /// Keeps an open sheet up: someone deciding for more than two minutes doesn't lose it (#47). It
  /// ends when the ask is answered or dismissed, the pause ends, or the block does.
  var doorPending: Bool {
    state.isBlocking && (state.door != nil || state.doorAskedAt != nil)
  }

  /// "Pause": the wait starts for this block; its shield alone lifts when it ends (D67, D136).
  func startDoor(_ block: BlockID?) { send(.doorChosen, [.startDoor(block)]) }

  func cancelDoor() { send(.doorCancelled, [.cancelDoor]) }
  func lockDoor() { send(.doorLocked, [.lockDoor]) }
  func dismissDoor() { send(.foreground, [.askDoor(nil)]) }

  /// Tonight's "Pause": the same sheet the block screen opens, for the block whose Pause it was;
  /// nil lets the sheet pick (D136).
  func askDoor(_ block: BlockID? = nil) { send(.foreground, [.askDoor(Date(), block: block)]) }

  // MARK: Permissions

  /// Asks again; iOS may not show the prompt after a denial, so Settings opens then (#45).
  func turnOnScreenTime() async {
    await requestScreenTime()
    if screenTime != .approved { openSystemSettings() }
  }

  // MARK: Purchase

  func setPurchased(_ purchased: Bool) {
    guard purchased != state.trial.purchased else { return }
    send(.entitlement, [.purchased(purchased)])
  }

  /// Opened before the App Store gave a price (D34), the price is asked for again first: it shows
  /// before Apple's sheet does, and a second empty answer is said as one rather than as a payment
  /// problem.
  func buy() async -> PurchaseOutcome {
    if price == nil {
      switch await Purchase.price() {
      case .success(let found): price = found
      case .failure(let problem):
        note(problem)
        return .problem(problem)
      }
    }
    let outcome = await Purchase.buy()
    if outcome.succeeded { Haptics.success() }
    switch outcome {
    case .purchased: setPurchased(true)
    case .problem(let problem): note(problem)
    case .cancelled, .pending: break
    }
    return outcome
  }

  func restore() async -> RestoreOutcome {
    let (found, sync) = await Purchase.restore()
    if case .failed(let problem) = sync { note(problem) }
    setPurchased(found)
    let outcome = RestoreOutcome(found: found, sync: sync)
    if outcome.succeeded { Haptics.success() }
    return outcome
  }

  /// Testing only: StoreKit's words into the activity log, on this phone alone.
  private func note(_ problem: StoreProblem) {
    #if DEBUG
      if DemoScenario.current != nil { return }
    #endif
    let log = StoreLog()
    log.append(StoreNote(at: Date(), problem: problem))
    storeNotes = log.read()
  }

  /// "Night 5 of 7 free." during the trial; nil once purchased or over (D33).
  func trialNight(now: Date) -> Int? {
    guard !state.trial.purchased, let start = state.trial.start else { return nil }
    return Trial.night(
      since: start, now: now, sleep: state.sleepBlock?.schedule, calendar: .current, config: config,
      off: state.offs, skipped: state.trial.skipped)
  }
}
