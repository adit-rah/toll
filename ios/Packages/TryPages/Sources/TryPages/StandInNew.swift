import Foundation
import Promises
import SetupPages
import StandIns

/// A phone with nothing on it, which fills in as someone goes through setup, so that the way from
/// "Get started" to Tonight can be walked and drawn.
struct StandInNew {
  private let person: Person
  private var own = OwnState()
  private var saidTimes = false
  private var hasApps = false
  private var hasStarted = false
  private var hasAlarm = false
  private var removed: Set<PlanLineKind> = []

  init(_ person: Person) { self.person = person }

  /// iPhone's list was closed with apps in it. Until "Start" setup holds the lock with a pause.
  mutating func choseApps(_ lock: StandInLock) {
    hasApps = true
    if !hasStarted { lock.pretend(.paused(.chosen, until: nil)) }
  }

  mutating func keep(_ command: AppCommand, _ lock: StandInLock) {
    switch command {
    case .own(let command): _ = own.keepSetup(command)
    case .plan(.usualTimes), .plan(.lockTimes): saidTimes = true
    case .plan(.told(PlanQuestion.wakes.rawValue, let answers)): hasAlarm = answers == ["alarm"]
    case .plan(.remove(let kind)): removed.insert(kind)
    case .plan(.add(let kind)): removed.remove(kind)
    case .lock(.resume) where hasApps:
      hasStarted = true
      lock.pretend(nil)
    default: break
    }
  }

  func show(in now: inout Snapshot) {
    now.own[.setup] = own[.setup]
    now.myLook = nil
    now.friendsNow = FriendsNow()
    if !hasStarted { now.usual = nil }
    if !hasApps {
      let lock = now.lock
      now.lock = LockStatus(
        lock.state, span: lock.span, apps: 0, unlocksLeft: lock.unlocksLeft, version: lock.version)
    }
    guard saidTimes || now.allowed[.health] == true else {
      (now.plan, now.tonight, now.facts) = (nil, nil, Facts())
      return
    }
    now.plan = now.plan.map(mine)
    if let tonight = now.tonight {
      now.tonight = Tonight(
        night: tonight.night, lines: tonight.lines.filter { !removed.contains($0.line.kind) })
    }
  }

  private func mine(_ plan: Plan) -> Plan {
    var lines = plan.lines.filter { !removed.contains($0.kind) }
    if hasAlarm { lines.append(PlanLine(.alarm, at: person.awake, reason: .theyChose)) }
    return Plan(
      lines: lines, leftOut: removed.map { LeftOut($0, .theyRemovedIt) }, from: plan.from)
  }
}
