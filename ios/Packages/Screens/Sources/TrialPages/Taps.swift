import Pages
import PlanPages
import Promises
import Trials

extension TenDays {
  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    // Once apps are locked, a phone left face up goes dark.
    if input == .leftAlone { return now.lock.isNight ? [.fade] : [] }
    if input == .tap("done") {
      state.asking = false
      return [.close]
    }
    if now.lock.isNight { return [] }
    if input == .tap("health") { return [.go(.healthCheck)] }
    guard now.around.health == .clear else { return [] }
    let here = Now(now)
    switch input {
    case .tap("new"): return [.go(.testInvitation)]
    case .tap("so-far"): return now.lock.isNight ? [] : [.go(.planSoFar)]
    case .tap("choose"): return [.go(.testChoose)]
    case .tap("not-now"): return own(.notNow) + [.close]
    case .choose("habit", let id): return chose(id, &state, here)
    case .tap("start"): return begin(state, here)
    case .tap("running"): return [.go(.testRunning)]
    case .tap("ready"): return [.go(.testReady)]
    // Asked once: a test that's ended can't be taken up again.
    case .tap("end"):
      state.asking = true
      return []
    case .tap("end-now"):
      state.asking = false
      return own(.end) + [.go(.testEnded)]
    case .tap("again"):
      state.pair = here.newest?.pair
      return [.go(.testStart)]
    case .tap("leave-out"): return own(.leaveTodayOut) + [.close]
    case .tap("see"): return [.go(.testNights)]
    case .tap("keep"): return [.go(.testKeep)]
    case .choose("keep", let id): return kept(id, &state, here)
    default: return []
    }
  }

  private static func chose(_ id: String, _ state: inout State, _ now: Now) -> [PageStep] {
    if id == "else" { return [.go(.testMore)] }
    let habit = Habit(rawValue: id)
    guard habit != nil || id == "unsure" else { return [] }
    state.pair = now.picking.pair(with: habit)
    return [.go(.testStart)]
  }

  private static func begin(_ state: State, _ now: Now) -> [PageStep] {
    guard now.mayStart else { return [.close] }
    return own(.start(now.pair(state))) + [.go(.testRunning)]
  }

  private static func kept(_ id: String, _ state: inout State, _ now: Now) -> [PageStep] {
    guard let pair = now.newest?.pair, now.stage == .ready else { return [.close] }
    if id == "more" {
      state.pair = pair
      return [.go(.testStart)]
    }
    let change = pair.changes.first { $0.habit.rawValue == id }
    guard change != nil || id == "none" else { return [] }
    let line = change.map { keepLine($0, now) } ?? []
    return own(.keep(change.map { [$0.habit] } ?? [])) + line + [.close]
  }

  /// What they keep becomes a line of their plan, where the plan has one for it.
  private static func keepLine(_ change: Change, _ now: Now) -> [PageStep] {
    guard let kind = change.habit.line, let time = change.time,
      now.snapshot.plan?.line(kind)?.time != time
    else { return [] }
    return [.send(.plan(.setLine(kind, time, ends: nil)))]
  }

  private static func own(_ command: TrialCommand) -> [PageStep] {
    (try? OwnCommand(TrialCommand.part, command)).map { [.send(.own($0))] } ?? []
  }
}
