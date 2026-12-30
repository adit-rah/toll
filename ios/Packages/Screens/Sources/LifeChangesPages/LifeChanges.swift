import CantSleepPages
import Foundation
import Pages
import Promises
import SetupPages
import Words

/// A new baby, a hard time, and coming back after months: each one tap to say, and one to undo.
public enum LifeChanges: Feature {
  public static let pages: [PageID] = [
    .newBaby, .hardTime, .pickUp, .babyOn, .hardOn, .shiftsOn, .ramadanOn, .stillIll,
  ]

  public struct State: Equatable, Sendable {}

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  /// The pages that say something is on, and what turns it off.
  private static let on: [PageID: Situation] = [
    .babyOn: .newBaby, .hardOn: .hardTime, .shiftsOn: .shifts, .ramadanOn: .ramadan,
  ]

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let words = LifeChangeWords()
    switch id {
    case .newBaby:
      return Page(
        id, .above, wayOut: .back, title: words.stayQuiet, lead: words.nothingAsked,
        main: PageButton("ok", words.stayQuietButton, .main))
    case .hardTime:
      return Page(
        id, .above, wayOut: .back, title: words.stopAsking, lead: words.remindersStop,
        main: PageButton("yes", words.yesStop, .main),
        others: [
          PageButton("no", words.noKeep, .outline),
          PageButton("help", words.shared.callOrTextForHelp),
        ])
    case .pickUp: return pickUp(now, words)
    case .stillIll: return stillIll(now, words)
    default: return since(id, now, words)
    }
  }

  /// Asked under the name they chose, a week on.
  private static func stillIll(_ now: Snapshot, _ words: LifeChangeWords) -> Page {
    guard now.situation.contains(.ill) else {
      return Page(.stillIll, .above, wayOut: .close, title: words.backToNormal)
    }
    return Page(
      .stillIll, .above, wayOut: .close, title: words.stillTrue,
      // The name they chose, as the list of changes has it.
      parts: [.card(Card(title: words.imIll))],
      main: PageButton("yes", words.shared.yes, .main),
      others: [PageButton("no", words.shared.no, .outline)])
  }

  /// "No" ends it as "Go back to normal" does, with the lock back on if being ill had paused it.
  private static func ended(_ now: Snapshot) -> [PageStep] {
    var paused = false
    if case .paused(.ill, _) = now.lock.state { paused = true }
    if case .pause(.ill, _) = now.lock.waiting { paused = true }
    return [.send(.plan(.set(.ill, false)))] + (paused ? [.send(.lock(.resume))] : [])
  }

  private static func since(_ id: PageID, _ now: Snapshot, _ words: LifeChangeWords) -> Page {
    guard let situation = on[id], now.situation.contains(situation) else {
      return Page(id, .above, wayOut: .close, title: words.backToNormal)
    }
    // Without the day it still ends in one tap.
    let day = started(situation, now)
    let title: Phrase =
      switch id {
      case .babyOn: words.baby(since: day)
      case .hardOn: words.hard(since: day)
      case .shiftsOn: words.shifts(since: day)
      default: words.ramadan(since: day)
      }
    return Page(
      id, .above, wayOut: .back, title: title,
      lead: id == .shiftsOn ? words.stillLock : words.quietStillLocks,
      main: PageButton("back-to-normal", words.backToNormal, .main),
      others: times(of: id, now) == nil
        ? [] : [PageButton("times", words.shared.changeTheTimes, .outline)])
  }

  /// Where its times are changed. Those pages say nothing at night, so none is offered then.
  private static func times(of id: PageID, _ now: Snapshot) -> PageID? {
    guard !now.lock.isNight else { return nil }
    return [.shiftsOn: .shifts, .ramadanOn: .ramadan][id]
  }

  /// The day it was last turned on, as the plan's history has it.
  private static func started(_ situation: Situation, _ now: Snapshot) -> String? {
    now.planHistory.first { $0.what == .situation(situation, true) }.map {
      Format.monthDay($0.at, in: now.calendar)
    }
  }

  /// The lock's own time for tonight, never one worked out here.
  private static func pickUp(_ now: Snapshot, _ words: LifeChangeWords) -> Page {
    guard !now.lock.isNight, let last = now.lastLockedLongAgo,
      let hours = now.usual?.byWeekday[now.night.weekday(in: now.calendar)],
      let then = last.date(at: TimeOfDay(20), in: now.calendar)
    else { return Page(.pickUp, .above, wayOut: .close, title: words.pickUp) }
    let lead = words.stillHere(
      month: Format.month(then, in: now.calendar), lock: Format.time(hours.lock))
    return Page(
      .pickUp, .above, wayOut: .close, title: words.pickUp, lead: lead,
      main: PageButton("start", words.startTonight, .main),
      others: [PageButton("fresh", words.startFresh, .outline)])
  }

  private static let heardStillIll = PageStep.send(.answer(message: "ask-stillIll", .yes))

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    if input == .leftAlone { return now.lock.isNight ? [.fade] : [] }
    switch (page, input) {
    // It couldn't be saved, and the home screen says why.
    case (_, .failed): return [.go(.tonight)]
    case (.newBaby, .tap("ok")): return [.send(.plan(.set(.newBaby, true))), .close]
    case (.stillIll, .tap("yes")): return [heardStillIll, .close]
    case (.stillIll, .tap("no")): return [heardStillIll] + ended(now) + [.close]
    case (.hardTime, .tap("yes")): return [.send(.plan(.set(.hardTime, true))), .close]
    case (.hardTime, .tap("no")): return [.close]
    case (.hardTime, .tap("help")): return [.go(.help)]
    case (.pickUp, .tap("start")): return [.send(.lock(.resume)), .close]
    case (.pickUp, .tap("fresh")): return [.send(.plan(.startOver)), .go(.setup)]
    case (_, .tap("times")): return times(of: page, now).map { [.go($0)] } ?? []
    case (_, .tap("back-to-normal")):
      return on[page].map { [.send(.plan(.set($0, false))), .close] } ?? []
    default: return []
    }
  }
}
