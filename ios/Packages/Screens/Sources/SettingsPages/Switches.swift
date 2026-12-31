import Foundation
import Pages
import Promises
import Words

/// What can speak up, and what's on the home screen.
public enum Switches: Feature {
  public static let pages: [PageID] = [.notifications, .editHome]

  public struct State: Equatable, Sendable {
    /// The home screen being arranged, until it's saved.
    var home: HomeOrder?
  }

  static let words = SwitchWords()
  static var shared: SharedWords { SharedWords() }

  public static func start(_ page: PageID, _ now: Snapshot) -> State { State() }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    id == .editHome ? editHome(state, now) : notifications(now)
  }

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    switch input {
    case .toggle(askFreeTime, let on) where page == .notifications:
      return [.send(.evening(.askAboutFreeTime(on)))]
    case .toggle(let id, let on) where page == .notifications:
      return MessageSwitch(rawValue: id).map { [.send(.turn(message: $0.rawValue, on: on))] } ?? []
    case .toggle(let id, let on):
      guard let part = HomeOrder.Part(rawValue: id) else { return [] }
      var home = home(state, now)
      if on { home.hidden.remove(part) } else { home.hidden.insert(part) }
      state.home = home
    case .move(let id, let to):
      guard let part = HomeOrder.Part(rawValue: id), moves(part) else { return [] }
      var home = home(state, now)
      let before = shown(home, now).filter(moves)
      var after = before.filter { $0 != part }
      after.insert(part, at: min(max(to, 0), after.count))
      // One that isn't listed now keeps its place among the others.
      var next = after.makeIterator()
      home.order = home.order.map { before.contains($0) ? next.next() ?? $0 : $0 }
      state.home = home
    case .tap("save"):
      return own(.home(home(state, now))) + [.close]
    case .leftAlone: return now.lock.isNight ? [.fade] : []
    default: break
    }
    return []
  }

  private static func home(_ state: State, _ now: Snapshot) -> HomeOrder {
    state.home ?? now.own[.homeOrder] ?? HomeOrder()
  }

  /// Last night is home's headline, and tasks are a line of tonight's list, sorted by their time.
  /// Neither has another place to go.
  private static func moves(_ part: HomeOrder.Part) -> Bool { part != .lastNight && part != .tasks }

  /// Without a daytime lock there's nothing to show or hide. A switch for a test would offer one, so
  /// it comes only after a clear no to the health question.
  private static func shown(_ home: HomeOrder, _ now: Snapshot) -> [HomeOrder.Part] {
    // The week's chart is on Sleep. What someone chose for it is still kept.
    home.order.filter { $0 != .thisWeek && now.own.does(.homePart($0)) }.filter {
      switch $0 {
      case .daytimeLock: !now.daytime.isEmpty
      case .test:
        !now.situation.contains(.healthCaution)
          && now.known(.healthAnswer)?.mayOfferEarlierNapOrTest == true
      default: true
      }
    }
  }

  /// At night a switch only says how it's set.
  static func end(_ on: Bool, _ now: Snapshot) -> Row.End {
    now.lock.isNight ? .nothing(on ? words.on : words.off) : .toggle(on)
  }

  // MARK: - Notifications and questions

  private static let askFreeTime = "ask-free-time"

  /// The question in the app, which "Don't ask again" turns off. There once there's free time to ask
  /// about, and for as long as it's off.
  static func canAskAboutFreeTime(_ now: Snapshot) -> Bool {
    now.asksAboutFreeTime == false
      || now.asksAboutFreeTime == true && now.plan?.line(.freeTime) != nil
  }

  private static func notifications(_ now: Snapshot) -> Page {
    let off = now.own[.switchedOff] ?? []
    func row(_ which: MessageSwitch, _ detail: Phrase?) -> Row {
      Row(
        which.rawValue, words.name(of: which), detail: detail,
        end: end(!off.contains(which.rawValue), now))
    }
    // The reminder is a line of the plan. Without it there's nothing to switch.
    let switches = now.own.switches.filter {
      $0 != .reminderBeforeLock || now.plan?.line(.reminder) != nil
    }
    let rows = switches.map { which in
      let time = which == .reminderBeforeLock ? now.reminder : nil
      return row(which, time.map { Format.time($0).phrase } ?? words.detail(of: which))
    }
    let asking =
      canAskAboutFreeTime(now)
      ? [
        Row(
          askFreeTime, words.askFreeTime, end: end(now.asksAboutFreeTime == true, now))
      ] : []
    return Page(
      .notifications, .list, wayOut: .back, title: words.notifications,
      lead: now.lock.isNight ? words.inTheMorning : nil,
      parts: (rows.isEmpty ? [] : [.rows(rows)]) + [.note(words.atMost)]
        + (asking.isEmpty ? [] : [.rows(asking)])
        + hears(now))
  }

  /// Only once iPhone has said yes is anyone told that they'll hear.
  private static func hears(_ now: Snapshot) -> [Part] {
    guard now.own.does(.faultNotes) else { return [] }
    switch now.allowed[.notifications] {
    case true: return [.note(words.faultsAlways)]
    case false: return [.note(words.wontHear)]
    case nil: return []
    }
  }

  // MARK: - Edit home screen

  private static func editHome(_ state: State, _ now: Snapshot) -> Page {
    let home = home(state, now)
    let shown = shown(home, now)
    func row(_ part: HomeOrder.Part) -> Row {
      Row(
        part.rawValue, words.name(of: part, daytime: now.daytime.first?.name),
        detail: detail(of: part, now), end: end(!home.hidden.contains(part), now),
        mark: now.lock.isNight ? nil : moves(part) ? .handle : .fixed)
    }
    // What keeps its place sits with tonight's times. The rows that can be dragged are a list of
    // their own, so a drag never counts one that can't.
    let fixed =
      [
        Row(
          "tonight", words.tonightsTimes, end: .nothing(words.alwaysShown),
          mark: now.lock.isNight ? nil : .fixed)
      ]
      + shown.filter { !moves($0) }.map(row)
    return Page(
      .editHome, .list, wayOut: .close, title: words.editHome,
      lead: now.lock.isNight ? words.inTheMorning : words.showOrHide,
      parts: [.rows(fixed), .rows(shown.filter(moves).map(row))],
      main: now.lock.isNight ? nil : PageButton("save", shared.save, .main))
  }

  private static func detail(of part: HomeOrder.Part, _ now: Snapshot) -> Phrase? {
    switch part {
    case .lastNight: words.needsHealth
    case .test: words.whileATestRuns
    case .thisWeek, .tasks: nil
    // Hours beside a lock that can't lock would read as a promise.
    case .daytimeLock:
      now.lock.outlook.willLock ? now.daytime.first.flatMap { hours(of: $0, now) } : nil
    }
  }

  private static func hours(of lock: DaytimeLock, _ now: Snapshot) -> Phrase? {
    guard now.sayable(lock.from), now.sayable(lock.to) else { return nil }
    let times = Format.range(lock.from, lock.to)
    return (lock.weekdays == [2, 3, 4, 5, 6] ? words.weekdays(times) : times).phrase
  }
}
