import Foundation
import Pages
import Promises
import SetupPages
import Words

/// The first tab: one time at the top, the next three things, and the one thing to do. What the lock is
/// doing comes from the lock's own answer.
public enum Home: Feature {
  public static let pages = [PageID.tonight]

  public struct State: Equatable, Sendable {
    /// When each command was last sent, so a second tap isn't a second command.
    var sent: [String: Date] = [:]

    func justSent(_ id: String, _ now: Snapshot) -> Bool {
      sent[id].map { Numbers.isSameTap(since: $0, at: now.now) } ?? false
    }
  }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    var screen = Screen(now: now, state: state, words: TonightWords())
    screen.build()
    return Page(
      .tonight, .home, parts: screen.parts, main: screen.main, tab: .tonight,
      pinsMain: screen.pinsMain)
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    switch input {
    case .tap("running"): return [.go(PageID("test-running"))]
    case .tap("tonight"): return [.go(.tonightWhy)]
    case .tap("lock-now"): return [.go(.lockNow)]
    case .tap("times"): return [.go(.lockTimes)]
    case .tap(let id) where id.hasPrefix("daytime-"): return [.go(.lockedApps)]
    case .tap("apps"): return [.ask(.chooseApps)]
    case .tap("access"):
      // iPhone asks only once. After a no, only Settings can change it.
      return [.ask(now.allowed[.screenTime] == false ? .systemSettings : .screenTime)]
    case .tap("tell-us"): return [.go(.tellUs)]
    case .tap("snag"): return [.go(.snag)]
    case .tap("question"):
      guard let asked = now.facts.value(.homeQuestion, at: now.now) else { return [] }
      // Opening one of these is the answer to it. The review stays on the Sleep tab.
      let putAway: [PageStep] =
        asked.isCoffeeCard
        ? asked.buttons.prefix(1).map { .send($0.command) }
        : asked.isReview ? [.send(.answer(message: asked.id, .yes))] : []
      return putAway + [.go(asked.opens)]
    case .tap("add-widget"): return Setup.openWidgetOffer(now)
    case .tap("first-window"): return [.go(.firstWindow)]
    case .tap("full-week"): return [.go(.fullWeek)]
    case .tap("tasks"): return [.go(.todaysTasks)]
    case .tap("lock-later"): return [.go(.lockLater)]
    case .tap("sleep-help"): return [.go(.cantSleep)]
    case .tap("unlock"):
      return [.go(now.locksAgainIfEnded == nil ? .unlockReasons : .endEarly)]
    case .choose(_, "im-up"): return send(.imUp, as: "im-up", &state, now)
    case .tap("undo"): return send(.undo(from: .app), as: "undo", &state, now)
    case .tap("keep"): return send(.keepLocked, as: "keep", &state, now)
    case .tap("again"): return send(.lockAgain, as: "again", &state, now)
    case .tap("setup"): return [.go(Setup.goesOn(now))]
    case .tap("on"): return send(.resume, as: "on", &state, now)
    case .tap("after-all"): return send(.useUsualTonight, as: "after-all", &state, now)
    case .tap("read-plan"):
      guard !state.justSent("read-plan", now),
        let command = try? OwnCommand("app", "tryAgain")
      else { return [] }
      state.sent["read-plan"] = now.now
      return [.send(.own(command))]
    case .tap("look"):
      // The same command every "Try again" sends, which the app answers as it does being opened.
      guard let command = try? OwnCommand("app", "tryAgain") else { return [] }
      state.sent["look"] = now.now
      return [.send(.own(command))]
    case .tap("retry"):
      guard let usual = now.usual else { return [.go(.lockTimes)] }
      return send(.setUsual(usual), as: "retry", &state, now)
    case .tap("outside"):
      state.sent["outside"] = now.now
      return [.send(.evening(.iWentOutside))]
    case .tap("alarm"): return [.go(.alarmTime)]
    case .tap(let id):
      return PlanLineKind(rawValue: id).flatMap { opens($0, now) }.map { [.go($0)] } ?? []
    // Once apps are locked for the night, a phone left face up goes dark.
    case .leftAlone:
      let day = now.lock.isOnlyDaytime(usual: now.usual, at: now.now, in: now.calendar)
      return now.lock.isNight && !day ? [.fade] : []
    default: return []
    }
  }

  private static func send(
    _ command: LockCommand, as id: String, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    guard !state.justSent(id, now) else { return [] }
    state.sent[id] = now.now
    return [.send(.lock(command))]
  }

  /// The page of the thing itself. "Apps lock" is about tonight's, as the big time is.
  private static func opens(_ kind: PlanLineKind, _ now: Snapshot) -> PageID? {
    switch kind {
    case .lock: .tonightWhy
    case .unlock: .nightLock
    case .freeTime: now.isFreeTime ? .addFreeTime : .freeTime
    case .tomorrowsTasks: .writeTasks
    case .dimLights, .reminder, .lastCoffee, .goOutside: PageID("why-\(kind.rawValue)")
    case .alarm: .alarmTime
    }
  }
}

extension PageID {
  public static let nightLock = PageID("night-lock")
  public static let lockTimes = PageID("lock-times")
}
