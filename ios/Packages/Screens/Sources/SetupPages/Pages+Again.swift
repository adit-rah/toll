import Foundation
import Pages
import Promises
import Words

/// The pages that differ for someone who has a lock already.
extension Setup {
  static func appsAgain(_ state: State, _ now: Snapshot) -> Page {
    let has = canLock(now)
    return Page(
      .whichApps, .view, wayOut: .back, step: step(3, state), title: words.whichApps,
      lead: words.leaveOut,
      main: has
        ? PageButton("keep-apps", words.keepApps(now.lock.apps), .main)
        : PageButton("choose", shared.continueOn, .main),
      others: [
        has
          ? PageButton("choose", words.chooseOthers, .quiet)
          : PageButton("no-lock", words.withoutLocking, .quiet)
      ], evening: state.hour(3))
  }

  static func planAgain(_ state: State, _ now: Snapshot) -> Page {
    guard let times = locksAgain(state, now) else {
      return nothingFound(.firstPlan, step: 5, state, now)
    }
    let why = willLock(state, now) ? nil : inTheWay(now)
    let picks = state.kept.choosesApps
    let locks =
      whenItLocks(times, now, apps: picks ? words.appsYouChoose : nil)
      + (picks ? [.note(words.listAfterStart)] : [])
    return Page(
      .firstPlan, .list, wayOut: .back, step: step(5, state), title: words.yourPlan,
      lead: words.nothingChangesYet, parts: why.map(nothingLocks) ?? locks,
      main: PageButton("start", why == nil ? words.start : words.startWithoutLocking, .main),
      evening: state.hour(5))
  }

  /// What the lock says once it has heard. Never what was asked of it.
  static func started(_ state: State, _ now: Snapshot) -> Page {
    let goOn = PageButton("home", shared.continueOn, .main)
    func says(
      _ title: Phrase, lead: Phrase? = nil, parts: [Part] = [], main: PageButton,
      others: [PageButton] = []
    ) -> Page {
      Page(
        .started, .view, title: title, lead: lead, parts: parts, main: main, others: others,
        evening: state.hour(5))
    }
    if let change = state.change, didNotTake(change.wanted, now) {
      let none = now.usual?.isSame(as: change.was) ?? true
      return says(
        none ? words.lockDidNotChange : words.keptSomeTimes, lead: whyNot(now),
        main: PageButton("fix", shared.changeTheTimes, .main),
        others: [PageButton("home", shared.done, .quiet)])
    }
    if let why = inTheWay(now) { return says(words.saved, parts: nothingLocks(why), main: goOn) }
    guard case .locks(let span?) = now.lock.outlook else { return says(words.saved, main: goOn) }
    return says(
      words.appsLock(startMoment(span.lock, now)),
      lead: waits(now) ? words.newTimesWait : nil, main: goOn)
  }

  static func waits(_ now: Snapshot) -> Bool { now.lock.waiting == .newTimes }

  /// It may take the weeknights and not the weekend.
  private static func didNotTake(_ wanted: UsualHours, _ now: Snapshot) -> Bool {
    !waits(now) && now.usual?.isSame(as: wanted) != true
  }

  private static func whyNot(_ now: Snapshot) -> Phrase? {
    switch now.facts.value(.lockRefused, at: now.now) {
    case .tooManyLockTimes: words.tooManyTimes(Numbers.lockPatterns)
    case .timerRefused: words.timesRefused
    case .readOnly: words.cannotRead
    default: nil
    }
  }
}
