import Foundation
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
    case .toggle(let id, let on) where page == .notifications:
      return MessageSwitch(rawValue: id).map { own(.turn($0, on: on)) } ?? []
    case .toggle(let id, let on):
      guard let part = HomeOrder.Part(rawValue: id) else { return [] }
      var home = home(state, now)
      if on { home.hidden.remove(part) } else { home.hidden.insert(part) }
      state.home = home
    case .move(let id, let to):
      guard let part = HomeOrder.Part(rawValue: id) else { return [] }
      var home = home(state, now)
      var shown = shown(home, now)
      let rest = home.order.filter { !shown.contains($0) }
      shown.removeAll { $0 == part }
      shown.insert(part, at: min(max(to, 0), shown.count))
      home.order = shown + rest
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

  /// Without a daytime lock there's nothing to show or hide. A switch for a test would offer one, so
  /// it comes only after a clear no to the health question.
  private static func shown(_ home: HomeOrder, _ now: Snapshot) -> [HomeOrder.Part] {
    home.order.filter {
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

  private static func notifications(_ now: Snapshot) -> Page {
    let off = now.own[.switchedOff] ?? []
    func row(_ which: MessageSwitch, _ detail: Phrase?) -> Row {
      Row(
        which.rawValue, words.name(of: which), detail: detail,
        end: end(!off.contains(which.rawValue), now))
    }
    var rows = MessageSwitch.allCases.map { row($0, words.detail(of: $0)) }
    if now.lock.outlook.willLock, let reminder = now.plan?.line(.reminder)?.time,
      now.sayable(reminder)
    {
      rows[0] = row(.reminderBeforeLock, Format.time(reminder).phrase)
    }
    return Page(
      .notifications, .list, wayOut: .back, title: words.notifications,
      lead: now.lock.isNight ? words.inTheMorning : nil,
      parts: [.rows(rows), .note(words.atMost), .note(words.faultsAlways)])
  }

  // MARK: - Edit home screen

  private static func editHome(_ state: State, _ now: Snapshot) -> Page {
    let home = home(state, now)
    let rows = shown(home, now).map { part in
      Row(
        part.rawValue, words.name(of: part, daytime: now.daytime.first?.name),
        detail: detail(of: part, now),
        end: end(!home.hidden.contains(part), now), mark: now.lock.isNight ? nil : .handle)
    }
    return Page(
      .editHome, .list, wayOut: .close, title: words.editHome,
      lead: now.lock.isNight ? words.inTheMorning : words.showOrHide,
      parts: [
        .rows([Row("tonight", words.tonightsTimes, end: .nothing(words.alwaysShown))]),
        .rows(rows),
      ],
      main: now.lock.isNight ? nil : PageButton("save", shared.save, .main))
  }

  private static func detail(of part: HomeOrder.Part, _ now: Snapshot) -> Phrase? {
    switch part {
    case .lastNight: words.needsHealth
    case .test: words.whileATestRuns
    case .thisWeek, .tasks: nil
    case .daytimeLock: now.daytime.first.flatMap { hours(of: $0, now) }
    }
  }

  private static func hours(of lock: DaytimeLock, _ now: Snapshot) -> Phrase? {
    guard now.sayable(lock.from), now.sayable(lock.to) else { return nil }
    let times = Format.range(lock.from, lock.to)
    return (lock.weekdays == [2, 3, 4, 5, 6] ? words.weekdays(times) : times).phrase
  }
}
