@preconcurrency import FamilyControls
import Foundation
import Observation
import TollCore
import TollData
import TollScreenTime

/// Onboarding's draft (D68, #144): the shortest path to a first locked night, fitted to the
/// person's sleep. Dusk, the deal for whoever must see it (D165), Fit Dusk to your sleep (Health or
/// not), your sleep, the time around it, Screen Time, the apps, home where the phone is (D153),
/// then Ready. Nothing reaches the shared state until Ready is done, so leaving halfway arms
/// nothing; the choices so far are kept in the app's own small file, so a closed app goes back
/// where it was from Dusk's Continue (`SetupDraft`, D133, D165), short of home's answer, which
/// stays in memory so no coordinate is written before Done.
@MainActor
@Observable
final class SetupModel {
  typealias Step = SetupDraft.Step

  /// A screen after Dusk: the deal (D165), or one of setup's steps.
  enum Screen: Hashable {
    case deal(SetupEntry.Deal)
    case step(Step)

    var setupStep: Step? {
      if case .step(let step) = self { return step }
      return nil
    }
  }

  let app: AppModel
  var path: [Screen]
  /// The steps kept progress reopens from Dusk's Continue; emptied once used, since going back to
  /// Dusk keeps nothing (D133).
  var kept: [Step] = []
  let draft: FitDraft
  var selection = FamilyActivitySelection()
  /// The home step's map and fix (D153), and its answer once given.
  let homeModel: SetHomeModel
  var homeAnswer: HomeAnswer?
  /// The deal's Buy now or Restore is waiting for the App Store.
  var working = false
  /// The purchase sheet's page for an answer to the deal's Buy now that wasn't bought (D133): Ask
  /// to Buy, refused, no answer, unconfirmed. Closing it goes on to setup.
  var buyPage: PurchasePage?
  /// The option that Buy now bought, for the page's Try again.
  var buyProduct: StoreProduct?
  /// The free nights' start as both Keychain copies read; read again at Dusk's button, since
  /// iCloud Keychain may have brought one from another phone meanwhile (D78).
  var trialStart: TrialStart
  /// Where the progress is kept; nil in demos, which keep nothing.
  @ObservationIgnored private let file: SetupDraftFile?
  /// The Keychain; nil in demos, which set `trialStart`.
  @ObservationIgnored private let clock: TrialClock?

  init(
    app: AppModel, path: [Screen] = [], draft: FitDraft? = nil, file: SetupDraftFile? = nil,
    clock: TrialClock? = nil
  ) {
    self.app = app
    self.path = path
    self.draft = draft ?? .fresh(app.config)
    self.file = file
    self.clock = clock
    trialStart = clock?.reading ?? TrialStart(thisPhone: nil, appleID: nil)
    homeModel = SetHomeModel(app: app)
    if let saved = file?.load() { resume(saved) }
  }

  /// The lock's hours, which Ready names: sleep with tonight's buffers around it.
  var lockSchedule: WeeklySchedule {
    draft.schedule.locking(before: draft.before.start, after: draft.after.start)
  }

  /// The earliest start on record, in the Keychain or already in the state (P-4).
  var startDate: Date? { [trialStart.start, app.state.trial.start].compactMap { $0 }.min() }

  /// What Ready can promise this phone (#46).
  func offer(now: Date, calendar: Calendar = .current) -> Trial.Offer {
    Trial.offer(
      start: startDate, purchased: app.state.trial.paid(at: now, config: app.config), now: now,
      sleep: draft.schedule,
      calendar: calendar, config: app.config)
  }

  func go(_ step: Step) { path.append(.step(step)) }

  // MARK: Dusk and the deal (D165)

  /// Dusk's button and the screen after it (`SetupEntry`).
  func entry(now: Date) -> SetupEntry {
    SetupEntry(
      kept: kept, start: trialStart, trial: app.state.trial, now: now, sleep: draft.schedule,
      calendar: .current, config: app.config)
  }

  /// Get started or Continue: the deal, the step kept progress was left on, or Fit Dusk to your
  /// sleep.
  func begin(now: Date = Date()) {
    if let clock { trialStart = clock.reading }
    switch entry(now: now).next {
    case .deal(let deal): path = [.deal(deal)]
    case .steps(let steps): path = steps.map(Screen.step)
    }
    kept = []
  }

  /// "Start my 7 free nights", or "Set up Dusk" with them used.
  func startSetup() { go(.fit) }

  /// Buy now, for the option chosen on the deal. Bought, setup goes on; any other answer but a
  /// closed payment sheet is said on the purchase sheet's page, and setup goes on when it's
  /// closed (D133).
  func buy(_ product: StoreProduct) async {
    working = true
    defer { working = false }
    let result = await app.buy(product)
    if result == .purchased { return goOnPaid() }
    guard let page = PurchasePage.welcome(result) else { return }
    buyProduct = product
    buyPage = page
  }

  /// Found, setup goes on; none found or no answer is said on its small sheet (#46, #201).
  func restore() async -> RestoreOutcome? {
    working = true
    defer { working = false }
    let answer = await app.restore()
    if answer == .restored {
      goOnPaid()
      return nil
    }
    return answer == .nothingFound || answer == .unanswered ? answer : nil
  }

  /// Paid while the deal is showing (bought, restored, or StoreKit answering late): there's nothing
  /// left for it to say, so setup goes on.
  func goOnPaid() {
    guard case .deal = path.last else { return }
    goOn()
  }

  /// The purchase sheet's page over the deal was closed: on to setup, once (D133).
  func pageClosed() {
    buyPage = nil
    buyProduct = nil
    if case .deal = path.last { goOn() }
  }

  /// From the deal to Fit Dusk to your sleep. Paid by then, the deal is no longer one of the
  /// screens behind it (`SetupEntry`, as for someone who had paid at Dusk's button), so Back goes
  /// to Dusk, whose Continue skips it; otherwise it stays behind, for Back.
  private func goOn() {
    if case .steps(let steps) = entry(now: Date()).next {
      path = steps.map(Screen.step)
    } else {
      go(.fit)
    }
  }

  // MARK: Fit Dusk to your sleep

  /// "Use Apple Health": iOS's sheet, then the usual times if there are enough nights; otherwise
  /// the same step asks.
  func useHealth() async {
    draft.reading = true
    draft.health = true
    draft.found(await app.readSleep())
    draft.reading = false
    go(.sleep)
  }

  func setMyself() {
    draft.health = false
    draft.found(nil)
    go(.sleep)
  }

  // MARK: Screen Time

  var screenTimeReady: Bool { app.screenTime == .approved }

  /// Screen Time alone (D68): location is asked on the home step, after the apps (D153).
  func allow() async {
    if app.screenTime != .approved { await app.requestScreenTime() }
  }

  // MARK: Blocklist and finish

  /// At least one thing to block, and no more than the limit across blocks (D29).
  var blocklistReady: Bool {
    !Blocklist.isEmpty(selection) && Blocklist.items(selection) <= app.config.blocks.maxApps
  }

  func blocklistChosen() { go(.home) }

  // MARK: Home (D153)

  /// "This is home": the point on the map, kept at Done.
  func homeHere() {
    guard let home = homeModel.home else { return }
    homeModel.moving = false
    homeAnswer = .here(home)
    go(.ready)
  }

  /// "Not home right now": nothing kept; Tonight offers home after the first night (D71).
  func notHomeNow() {
    homeAnswer = .notHomeNow
    go(.ready)
  }

  /// "Skip": nothing kept, and Tonight's offer put away; Settings keeps it.
  func skipHome() {
    homeAnswer = .skipped
    go(.ready)
  }

  /// The night's block, at home if it was confirmed; otherwise it runs on its hours wherever the
  /// phone is (D68, the engine's D37 path). Built here, sent once at the end.
  var sleepBlock: Block {
    Block(
      name: Copy.Setup.nightName, kind: .sleep, place: homeAnswer?.place?.id,
      schedule: draft.schedule, apps: Blocklist.encode(selection))
  }

  func finish() {
    app.finishSetup(sleep: sleepBlock, home: homeAnswer ?? .notHomeNow, fit: draft.fit)
    file?.clear()
  }

  // MARK: Kept progress (D133)

  /// Written on each step and after the apps are picked; back on Dusk or the deal there's nothing
  /// to keep.
  func keep() {
    guard let file else { return }
    guard let step = path.last?.setupStep else { return file.clear() }
    file.save(
      SetupDraft(
        step: step, asleep: draft.asleep, wake: draft.wake, weekendsDiffer: draft.weekendsDiffer,
        weekendAsleep: draft.weekendAsleep, weekendWake: draft.weekendWake, before: draft.before,
        after: draft.after, health: draft.health, estimate: draft.estimate,
        apps: Blocklist.encode(selection)))
  }

  /// The choices back as they were, and the screens up to the one left on, short of any whose way
  /// in no longer holds (`SetupDraft.path`), for Dusk's Continue.
  private func resume(_ saved: SetupDraft) {
    draft.found(saved.estimate)
    draft.asleep = saved.asleep
    draft.wake = saved.wake
    draft.weekendsDiffer = saved.weekendsDiffer
    draft.weekendAsleep = saved.weekendAsleep
    draft.weekendWake = saved.weekendWake
    draft.before = saved.before
    draft.after = saved.after
    draft.health = saved.health
    selection = Blocklist.selection(from: saved.apps)
    kept = saved.path(
      hoursValid: draft.isValid, screenTime: screenTimeReady, appsChosen: blocklistReady)
  }
}

extension SetupDraft.Step {
  /// The progress bar counts the six questions; Ready is not one.
  var number: Int? {
    switch self {
    case .fit: 1
    case .sleep: 2
    case .around: 3
    case .screenTime: 4
    case .blocklist: 5
    case .home: 6
    case .ready: nil
    }
  }

  static let questions = 6
}
