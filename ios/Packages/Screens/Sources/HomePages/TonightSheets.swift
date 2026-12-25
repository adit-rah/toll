import Foundation
import Promises
import Words

/// The pages that open over tonight. They're a flow of their own, so Close comes back to home.
public enum TonightSheets: Feature {
  public static let pages: [PageID] = [
    .lockNow, .goodnight, .tonightWhy, .lockLater, .lockLaterTime, .skipTonight, .endEarly,
    .sleepInDay,
  ]

  public struct State: Equatable, Sendable {
    var sentAt: Date?
    var undone = false
    /// Where the wheel on "Choose a time" came to rest.
    var later: TimeOfDay?

    func justSent(_ now: Snapshot) -> Bool {
      sentAt.map { now.now.timeIntervalSince($0) < Numbers.resendSeconds } ?? false
    }
  }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    let words = TonightWords()
    return switch id {
    case .goodnight: goodnight(state, now, words)
    case .tonightWhy: why(state, now, words)
    case .lockLater: later(now, words)
    case .lockLaterTime: laterTime(state, now, words)
    case .skipTonight: skip(state, now, words)
    case .endEarly: endEarly(state, now, words)
    case .sleepInDay: sleepInDay(now, words)
    default: lockNow(state, now, words)
    }
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    switch input {
    case .tap("close"): return [page == .lockNow ? .back : .close]
    case .tap("lock"), .tap("drag"):
      if now.asksAboutDaySleep(lockingAt: now.now) { return [.go(.sleepInDay)] }
      return lock(&state, now)
    case .choose(_, "yes"): return lock(&state, now)
    case .choose(_, "no"): return [.close]
    case .tap("undo"):
      guard !state.undone else { return [.close] }
      state.undone = true
      return [.send(.lock(.undo(from: .app))), .close]
    case .tap("usual"): return once(.useUsualTonight, &state, now)
    case .tap("skip-now"): return once(.skipTonight, &state, now)
    case .tap("later-or-skip"): return [.go(.lockLater)]
    case .choose(_, "choose"): return [.go(.lockLaterTime)]
    case .choose(_, "skip"): return [.go(.skipTonight)]
    case .choose(_, let choice):
      return answer(choice, &state, now)
    case .time("time", let time):
      state.later = time
      return []
    case .tap("save"):
      guard let window = laterWindow(now) else { return [.close] }
      let chosen = chosenTime(state, window, now)
      guard window.contains(chosen) else { return [] }
      return once(.lockLater(chosen), &state, now)
    case .tap("keep"):
      guard case .waiting = now.lock.state else { return [.close] }
      return once(.keepLocked, &state, now)
    case .leftAlone:
      if now.lock.isNight { return [.fade] }
      return page == .goodnight ? [.close] : []
    default: return []
    }
  }

  /// Sends it, unless it just was, and goes home.
  private static func once(_ command: LockCommand, _ state: inout State, _ now: Snapshot)
    -> [PageStep]
  {
    guard !state.justSent(now) else { return [.close] }
    // Things changed since the page was drawn: it stays, and says what's so now.
    if case .refused = now.answer(command) { return [] }
    state.sentAt = now.now
    return [.send(.lock(command)), .close]
  }

  private static func lock(_ state: inout State, _ now: Snapshot) -> [PageStep] {
    guard !state.justSent(now), !now.lock.isLocked else { return [.go(.goodnight)] }
    state.sentAt = now.now
    state.undone = false
    return [.send(.lock(.lockNow(from: .app))), .go(.goodnight)]
  }

  private static func answer(_ choice: String, _ state: inout State, _ now: Snapshot)
    -> [PageStep]
  {
    switch choice {
    case "unlock": return once(.endEarlyLock, &state, now)
    case "urgent":
      guard !state.justSent(now) else { return [.go(.unlocked)] }
      if case .refused = now.answer(.unlock(.urgent)) { return [] }
      state.sentAt = now.now
      return [.send(.lock(.unlock(.urgent))), .go(.unlocked)]
    default:
      guard let minutes = Int(choice), let span = now.lock.span else { return [] }
      return once(.lockLater(span.lock.addingTimeInterval(Double(minutes) * 60)), &state, now)
    }
  }
}
