@preconcurrency import FamilyControls
import Foundation
import Observation
import TollCore
import TollData
import TollScreenTime

/// Onboarding's draft (D68, #144): the shortest path to a first locked night, fitted to the
/// person's sleep. Fit Dusk to your sleep (Health or not), your sleep, the time around it, Screen
/// Time, the apps, home where the phone is (D153), then Ready. Nothing reaches the shared state
/// until Ready is done, so leaving halfway arms nothing; the choices so far are kept in the app's
/// own small file, so a closed app opens where it was (`SetupDraft`, D133), short of home's answer,
/// which stays in memory so no coordinate is written before Done.
@MainActor
@Observable
final class SetupModel {
  typealias Step = SetupDraft.Step

  let app: AppModel
  var path: [Step]
  let draft: FitDraft
  var selection = FamilyActivitySelection()
  /// The home step's map and fix (D153), and its answer once given.
  let homeModel: SetHomeModel
  var homeAnswer: HomeAnswer?
  /// Welcome's "Buy it now": the choice of Legacy Edition or Monthly over Welcome (D163).
  var buying = false
  /// The choice opened on one of its pages, for demos of an answer over Welcome (D133).
  var buyPage: PurchasePage?
  /// The App Store answered something on the choice over Welcome: closing it goes on to setup.
  var buyAnswered = false
  /// Where the progress is kept; nil in demos, which keep nothing.
  @ObservationIgnored private let file: SetupDraftFile?

  init(
    app: AppModel, path: [Step] = [], draft: FitDraft? = nil, file: SetupDraftFile? = nil
  ) {
    self.app = app
    self.path = path
    self.draft = draft ?? .fresh(app.config)
    self.file = file
    homeModel = SetHomeModel(app: app)
    if let saved = file?.load() { resume(saved) }
  }

  /// The lock's hours, which Ready names: sleep with tonight's buffers around it.
  var lockSchedule: WeeklySchedule {
    draft.schedule.locking(before: draft.before.start, after: draft.after.start)
  }

  /// The trial's start from the Keychain: a reinstall keeps it (P-4).
  var trialStart = TrialClock().start

  /// What Welcome and Ready can promise this phone (#46).
  func offer(now: Date, calendar: Calendar = .current) -> Trial.Offer {
    Trial.offer(
      start: trialStart, purchased: app.state.trial.paid(at: now, config: app.config), now: now,
      sleep: draft.schedule,
      calendar: calendar, config: app.config)
  }

  func go(_ step: Step) { path.append(step) }

  // MARK: Welcome

  /// "Buy it now": the choice of Legacy Edition or Monthly (D163). Bought, setup goes on (#144);
  /// any other answer is said on the sheet first, and setup goes on when it's closed (D133).
  /// Closed with nothing asked of the App Store, Welcome stays.
  func buyNow() {
    buyAnswered = false
    buying = true
  }

  /// The choice over Welcome was closed: on to setup, once, if the App Store was asked.
  func boughtOrNot() {
    buyPage = nil
    if buyAnswered, path.isEmpty { go(.fit) }
    buyAnswered = false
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

  /// Written on each step and after the apps are picked; back on Welcome there's nothing to keep.
  func keep() {
    guard let file else { return }
    guard let step = path.last else { return file.clear() }
    file.save(
      SetupDraft(
        step: step, asleep: draft.asleep, wake: draft.wake, weekendsDiffer: draft.weekendsDiffer,
        weekendAsleep: draft.weekendAsleep, weekendWake: draft.weekendWake, before: draft.before,
        after: draft.after, health: draft.health, estimate: draft.estimate,
        apps: Blocklist.encode(selection)))
  }

  /// The choices back as they were, and the screens up to the one left on, short of any whose way
  /// in no longer holds (`SetupDraft.path`).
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
    path = saved.path(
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
