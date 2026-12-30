import Foundation
import Pages
import Promises
import SetupPages
import Words

/// The first tab. It says what the lock is doing, from the lock's own answer, and the one thing to do.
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
      .tonight, .home, parts: screen.parts, main: screen.main, others: screen.others,
      tab: .tonight, beside: screen.beside, pinsMain: screen.pinsMain)
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    switch input {
    case .tap("running"): return [.go(PageID("test-running"))]
    case .tap("tonight"): return [.go(.tonightWhy)]
    case .tap("lock-now"): return [.go(.lockNow)]
    case .tap("times"): return [.go(.lockTimes)]
    case .tap("daytime"): return [.go(.lockedApps)]
    case .tap("apps"): return [.ask(.chooseApps)]
    case .tap("access"):
      // iPhone asks only once. After a no, only Settings can change it.
      return [.ask(now.allowed[.screenTime] == false ? .systemSettings : .screenTime)]
    case .tap("tell-us"): return [.go(.tellUs)]
    case .tap("snag"): return [.go(PageID("snag"))]
    case .tap("question"):
      return now.facts.value(.homeQuestion, at: now.now).map { [.go($0.opens)] } ?? []
    case .tap("card-0"): return cardButton(0, now)
    case .tap("card-1"): return cardButton(1, now)
    case .choose(_, "sleep-help"): return [.go(.cantSleep)]
    case .choose(_, "unlock"):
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
    case .tap("week-ok"): return saidWeek(now)
    case .tap("week-dont-wait"): return saidWeek(now) + [.send(.plan(.dontWait))]
    case .tap("alarm"): return [.go(.alarmTime)]
    case .tap("snag"): return [.go(.snag)]
    case .tap("add-free"): return [.go(.addFreeTime)]
    case .tap("end-free"):
      guard !state.justSent("end-free", now) else { return [] }
      state.sent["end-free"] = now.now
      return [.send(.evening(.endFreeTime))]
    case .tap("keep-tasks"):
      guard !state.justSent("keep-tasks", now) else { return [] }
      state.sent["keep-tasks"] = now.now
      let screen = Screen(now: now, state: state, words: TonightWords())
      return screen.tasksForToday.filter { !$0.done }.map {
        .send(.evening(.keepForTomorrow($0.id)))
      }
    case .tap(let id) where id.hasPrefix("task."):
      guard let task = now.tasks.first(where: { "task.\($0.id.uuidString)" == id }) else {
        return []
      }
      return [.send(.evening(.tick(task.id, !task.done)))]
    case .tap(let id):
      return PlanLineKind(rawValue: id).flatMap(opens).map { [.go($0)] } ?? []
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

  private static func opens(_ kind: PlanLineKind) -> PageID? {
    switch kind {
    case .lock: .nightLock
    case .freeTime: .freeTime
    case .dimLights, .reminder: .yourPlan
    case .tomorrowsTasks: .writeTasks
    case .lastCoffee: .lastCoffee
    case .alarm, .goOutside, .unlock: nil
    }
  }
}

extension PageID {
  public static let nightLock = PageID("night-lock")
  public static let lockTimes = PageID("lock-times")
}

/// The home screen while it's being put together.
struct Screen {
  let now: Snapshot
  let state: Home.State
  let words: TonightWords
  var parts: [Part] = []
  var main: PageButton?
  var others: [PageButton] = []
  var beside = false
  var pinsMain = false

  var shared: SharedWords { words.shared }

  mutating func headline(
    _ above: Phrase, _ value: Phrase, _ below: Phrase? = nil, locked: Bool = false,
    opens: Bool = false
  ) {
    parts.append(
      .bigTime(
        above: above, value: value, below: below, locked: locked,
        opens: opens && !now.lock.isNight ? "tonight" : nil))
  }

  func button(_ id: String, _ label: Phrase, _ kind: PageButton.Kind = .main) -> PageButton {
    PageButton(id, label, kind, enabled: !state.justSent(id, now))
  }

  mutating func build() {
    switch now.lock.state {
    case .broken(let fault): broken(fault)
    case .notSetUp(let missing): notSetUp(missing)
    case .overdue(let since): unlockedLate(at: now.now, due: since)
    case .skipped: skipped()
    case .paused where Setup.holdsLock(now): held()
    case .paused(_, let until): paused(until)
    case .away: away()
    case .locked(let locked): self.locked(locked)
    case .waiting(let opens): waiting(opens)
    case .unlocked(_, let again): unlocked(again)
    case .due: due()
    case .open:
      // With no apps or no time there's nothing to say a lock time about.
      if now.lock.outlook == .wontLock(.noApps) {
        notSetUp(.apps)
      } else if now.lock.outlook == .wontLock(.noTimes) {
        notSetUp(.times)
      } else if !lastNight() {
        day()
      }
    }
    unreadablePlan()
    hitASnag()
    warnings()
    refusal()
    snagCard()
  }

  /// Last, so that it never pushes the lock's own line down, and never in bed.
  private mutating func snagCard() {
    guard now.snagToTell != nil, !now.lock.isNight else { return }
    parts.append(.card(Card(title: shared.hitASnag, opens: "snag")))
  }

  /// Under what the lock says for itself. In bed there's nothing to do about it.
  private mutating func hitASnag() {
    guard !now.lock.isNight, now.snagToTell != nil else { return }
    parts.append(.card(Card(title: shared.hitASnag, opens: "snag")))
  }

  /// A drive can't wait for a better moment, so this stands over whatever else home says.
  private mutating func warnings() {
    guard !now.lock.isNight, needsDrivingWarning else { return }
    parts.insert(.warning(Screen.drivingWarning), at: 0)
  }

  /// Said once the night is over or before it starts: in bed there's nothing to do about it.
  private mutating func unreadablePlan() {
    guard now.planState == .unreadable, !now.lock.isNight else { return }
    var lock: Date?
    if case .locks(let span?) = now.lock.outlook { lock = span.lock }
    parts.append(.note(words.planUnreadable(stillLockingAt: lock.map { now.clock($0) })))
    others.append(button("read-plan", words.tryAgain, .outline))
  }

  private mutating func refusal() {
    if let why = now.refusal {
      parts.append(.note(words.refusal(why)))
    }
  }
}
