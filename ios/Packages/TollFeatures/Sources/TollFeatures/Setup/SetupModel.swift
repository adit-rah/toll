@preconcurrency import FamilyControls
import Foundation
import Observation
import TollCore
import TollData
import TollScreenTime

/// Onboarding's draft (D68, #144): the shortest path to a first locked night, fitted to the
/// person's sleep. Fit Dusk to your sleep (Health or not), your sleep, the time around it, Screen
/// Time, the apps, then Ready; home comes later, from Tonight or Settings (`SetHomeModel`). Nothing
/// reaches the shared state until Ready is done, so leaving halfway arms nothing; the choices so far
/// are kept in the app's own small file, so a closed app opens where it was (`SetupDraft`, D133).
@MainActor
@Observable
final class SetupModel {
  typealias Step = SetupDraft.Step

  let app: AppModel
  var path: [Step]
  let draft: FitDraft
  var selection = FamilyActivitySelection()
  /// Welcome's "Buy it now": waiting for the App Store sheet.
  var buying = false
  /// "Buy it now" that didn't go through, said over Welcome before setup goes on (D133).
  var buyPage: PurchasePage?
  /// Where the progress is kept; nil in demos, which keep nothing.
  @ObservationIgnored private let file: SetupDraftFile?

  init(
    app: AppModel, path: [Step] = [], draft: FitDraft? = nil, file: SetupDraftFile? = nil
  ) {
    self.app = app
    self.path = path
    self.draft = draft ?? .fresh(app.config)
    self.file = file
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
      start: trialStart, purchased: app.state.trial.purchased, now: now, sleep: draft.schedule,
      calendar: calendar, config: app.config)
  }

  func go(_ step: Step) { path.append(step) }

  // MARK: Welcome

  /// "Buy it now": the App Store's sheet. Bought or closed, setup goes on (#144); any other answer
  /// is said over Welcome first, and setup goes on when its page is closed (D133).
  func buyNow() async {
    buying = true
    defer { buying = false }
    buyPage = PurchasePage.welcome(await app.buy())
    if buyPage == nil { go(.fit) }
  }

  /// The page over Welcome was closed: on to setup, once.
  func boughtOrNot() {
    if path.isEmpty { go(.fit) }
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

  /// Screen Time alone (D68): location is asked only when home is set, after the first night.
  func allow() async {
    if app.screenTime != .approved { await app.requestScreenTime() }
  }

  // MARK: Blocklist and finish

  /// At least one thing to block, and no more than the limit across blocks (D29).
  var blocklistReady: Bool {
    !Blocklist.isEmpty(selection) && Blocklist.items(selection) <= app.config.blocks.maxApps
  }

  func blocklistChosen() { go(.ready) }

  /// The Sleep block with no place: until home is set it runs on its hours wherever the phone is
  /// (D68, the engine's D37 path). Built here, sent once at the end.
  var sleepBlock: Block {
    Block(
      name: Copy.Setup.nightName, kind: .sleep, place: nil, schedule: draft.schedule,
      apps: Blocklist.encode(selection))
  }

  func finish() {
    app.finishSetup(sleep: sleepBlock, home: nil, fit: draft.fit)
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
  /// The progress bar counts the five questions; Ready is not one.
  var number: Int? {
    switch self {
    case .fit: 1
    case .sleep: 2
    case .around: 3
    case .screenTime: 4
    case .blocklist: 5
    case .ready: nil
    }
  }

  static let questions = 5
}
