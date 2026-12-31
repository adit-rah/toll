import Foundation
import Pages
import Promises
import Words

extension PageID {
  /// "What do you need?", from a locked app and from "Unlock my apps".
  public static let unlock = PageID("unlock")
  public static let unlockWait = PageID("unlock-wait")
  public static let unlockedForNow = PageID("unlocked")
  public static let noUnlocksLeft = PageID("unlock-none-left")

  static let cantSleep = PageID("cant-sleep")
  static let help = PageID("help")
}

/// Opening locked apps. "It's urgent" is on every one of these pages where an app could be locked.
public enum LockedFlow: Feature {
  public static let pages: [PageID] = [.unlock, .unlockWait, .unlockedForNow, .noUnlocksLeft]

  public struct State: Sendable, Equatable {
    var asked: Asked?
  }

  /// What they tapped here, to tell a refusal from 5 minutes that are over.
  struct Asked: Sendable, Equatable {
    let kind: UnlockKind
    let at: Date
    /// When apps are locked again, had it been given.
    var over: Date { at.addingTimeInterval(kind == .urgent ? 300 : 360) }
  }

  static let words = LockedWords()
  static var shared: SharedWords { SharedWords() }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    switch LockedMoment(now) {
    case .locked:
      let isOut = now.hasNoUnlocksLeft && !now.mayGetUp
      return id == .noUnlocksLeft && isOut ? noneLeft(now) : choices(id, state, now)
    case .waiting(let seconds): return wait(id, seconds, state, now)
    case .unlockedFor(let minutes, let thenLocks):
      return Page(
        id, .above, title: words.unlockedFor(minutes: minutes),
        lead: thenLocks ? words.thenTheyLock : nil, main: close,
        others: (thenLocks ? [lockAgain] : []) + help(id, now))
    case .unlocked(let locksByItself): return unlocked(id, locksByItself, now)
    case .overdue:
      return Page(
        id, .above, wayOut: .close, title: words.shouldBeUnlocked,
        main: PageButton("urgent", shared.unlockMyApps, .main), others: help(id, now))
    }
  }

  // MARK: - Pages

  private static func choices(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let isUp = state.asked.map { now.now >= $0.over } ?? false
    let wasRefused = state.asked?.kind == .fiveMinutes && !isUp
    let refused =
      now.isKnownLocked
      ? (title: words.stillLocked, lead: words.cantStart)
      : (title: words.cantStartNow, lead: words.urgentWorks)
    var choices = [Choice("urgent", shared.itsUrgent, detail: rightAway(now))]
    if now.mayGetUp {
      let detail = now.knowsWhatToLock ? words.untilTonight : words.unlocksNow
      choices.append(Choice("up", words.imUp, detail: detail))
    } else if now.knowsWhatToLock, !wasRefused {
      choices.append(Choice("five", words.fiveMinutes, detail: words.inOneMinute(unlocksLeft(now))))
    }
    var rows = [Row("help", shared.callOrTextForHelp)]
    if !now.isOnlyDaytime {
      rows.insert(Row("awake", shared.iCantSleep, detail: shared.seeWhatCanHelp), at: 0)
    }
    return Page(
      id, .list, wayOut: .back,
      title: wasRefused ? refused.title : isUp ? words.timeIsUp : words.whatDoYouNeed,
      lead: wasRefused ? refused.lead : nil,
      parts: [.choices(id: "need", choices, chosen: [], many: false), .rows(rows)],
      main: leave(now))
  }

  /// How long "It’s urgent" opens apps for. After the lock's file was lost nothing locks them again.
  private static func rightAway(_ now: Snapshot) -> Phrase {
    now.knowsWhatToLock ? words.fiveRightAway : words.unlocksNow
  }

  private static func unlocksLeft(_ now: Snapshot) -> (Int, of: Int)? {
    guard let left = now.lock.unlocksLeft, let all = now.rules.unlocksAWeek, left <= all else {
      return nil
    }
    return (left, all)
  }

  private static func noneLeft(_ now: Snapshot) -> Page {
    Page(
      .noUnlocksLeft, .list, wayOut: .close, title: words.noneLeft,
      lead: now.rules.unlocksAWeek.flatMap { $0 > 0 ? words.moreOnMonday($0) : nil },
      parts: [urgent(words.stillWorks)], main: leave(now), others: [help])
  }

  /// "Lock apps early" waits a minute too, and then there are more than 5 minutes, so that's only
  /// promised to someone who asked for it here or can't have meant anything else.
  private static func wait(
    _ id: PageID, _ seconds: Int, _ state: State, _ now: Snapshot
  ) -> Page {
    let isForFive = state.asked?.kind == .fiveMinutes || now.lock.tonight != .byHand
    return Page(
      id, .above, title: words.unlockIn(seconds: seconds),
      lead: isForFive ? words.thenFiveMinutes : nil, parts: [urgent(rightAway(now))], main: keep,
      others: [help], everySecond: true)
  }

  /// Nothing should be locked. Someone who came here because an app is still has a way in.
  private static func unlocked(_ id: PageID, _ locksByItself: Bool, _ now: Snapshot) -> Page {
    var canLock = false
    if case .unlocked = now.lock.state { canLock = now.knowsWhatToLock }
    let anyway = PageButton("urgent", shared.unlockMyApps, .outline)
    // Someone who opened this with nothing locked is asked what they came for.
    let asks = !canLock && id == .unlock
    return Page(
      id, .above, title: asks ? words.isOneLocked : words.unlocked,
      lead: locksByItself ? nil : words.mayNotLock, main: close,
      others: (canLock ? [lockAgain] : id == .unlock ? [anyway] : []) + help(id, now))
  }

  /// The same row as on "What do you need?", over the main button, so it's found where it was before.
  private static func urgent(_ detail: Phrase) -> Part {
    .choices(
      id: "need", [Choice("urgent", shared.itsUrgent, detail: detail)], chosen: [], many: false)
  }

  /// Nobody is asked to keep apps locked that may be open.
  private static func leave(_ now: Snapshot) -> PageButton { now.isKnownLocked ? keep : close }
  private static var keep: PageButton { PageButton("keep", shared.keepThemLocked, .main) }
  private static var close: PageButton { PageButton("close", shared.close, .main) }
  private static var lockAgain: PageButton { PageButton("lock", words.lockAgain, .outline) }

  private static var help: PageButton { PageButton("help", shared.callOrTextForHelp) }

  /// While nothing is locked: on the page a locked app opens, so a person is 2 taps away from it
  /// whatever the lock is doing, and after "It's urgent".
  private static func help(_ id: PageID, _ now: Snapshot) -> [PageButton] {
    if case .unlocked(.urgent, _) = now.lock.state { return [help] }
    return id == .unlock ? [help] : []
  }

  // MARK: - What a tap does

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    switch input {
    case .leftAlone: return now.lock.isNight ? [.fade] : []
    case .tap("urgent"), .choose("need", "urgent"):
      state.asked = Asked(kind: .urgent, at: now.now)
      return [.send(.lock(.unlock(.urgent))), .go(.unlockedForNow)]
    case .choose("need", "five"):
      if now.hasNoUnlocksLeft { return [.go(.noUnlocksLeft)] }
      state.asked = Asked(kind: .fiveMinutes, at: now.now)
      return [.send(.lock(.unlock(.fiveMinutes))), .go(.unlockWait)]
    case .choose("need", "up"):
      state.asked = nil
      return [.send(.lock(.imUp)), .go(.unlockedForNow)]
    case .tap("awake"): return [.go(.cantSleep)]
    case .tap("help"):
      // From there apps may be open for longer than what was asked for here.
      state.asked = nil
      return [.go(.help)]
    case .tap("keep"):
      state.asked = nil
      // Only a wait has something to call off.
      if case .waiting = now.lock.state { return [.send(.lock(.keepLocked)), .close] }
      return [.close]
    case .tap("lock"):
      state.asked = nil
      return [.send(.lock(.lockAgain)), .close]
    case .tap("close"): return [.close]
    default: return []
    }
  }
}
