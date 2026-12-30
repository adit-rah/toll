import Alarm
import Foundation
import Promises
import Words

/// When someone wakes up, and whether iPhone will ring. A page says an alarm is on only when iPhone
/// has listed it. Otherwise it says to set one's own.
public enum Mornings: Feature {
  public static let pages: [PageID] = [
    .yourMornings, .alarmTime, .anotherTime, .alarmSet, .saturday,
  ]

  public struct State: Sendable, Equatable {
    /// From the wheel, until they choose which days it's for.
    var other: TimeOfDay?
    /// Chosen, and waiting for iPhone's own question to be answered.
    var waiting: Wish?
    /// What they last chose here, so nothing older is called on before it's there.
    var wanted: Wish?
    var chosenAt: Date?
    /// The plan's offer as it was when these pages were opened. Its times are the only ones they
    /// show, and it's the only one they answer.
    var offer: PlanOffer?
  }

  /// What a tap on a choice asks for.
  enum Wish: Sendable, Equatable {
    case everyDay(TimeOfDay)
    case extraHour(TimeOfDay, weekend: TimeOfDay)
    case once(Night, TimeOfDay)

    var time: TimeOfDay {
      switch self {
      case .everyDay(let time), .extraHour(let time, _), .once(_, let time): time
      }
    }
  }

  static var words: MorningWords { MorningWords(name: .current) }
  static var shared: SharedWords { words.shared }

  public static func start(_ page: PageID, _ now: Snapshot) -> State {
    State(offer: now.offer)
  }

  public static func page(_ id: PageID, _ state: State, _ now: Snapshot) -> Page {
    if now.lock.isNight { return atNight(id, now) }
    return switch id {
    case .yourMornings: later(now).map { yourMornings($0, now) } ?? choose(id, state, now)
    case .anotherTime: another(state, now)
    case .alarmSet: standing(state, now)
    case .saturday: asksAboutSaturday(now) ? saturday(now) : choose(id, state, now)
    default: choose(id, state, now)
    }
  }

  /// Nothing is changed after the lock. A page left open says how the alarm stands.
  private static func atNight(_ id: PageID, _ now: Snapshot) -> Page {
    let title =
      switch now.nextAlarm {
      case .on: words.alarmOn
      case .noAlarm: words.noAlarm
      case .unknown: words.setYourOwn
      case .setYourOwn(let ring, _):
        // The lock's own times are the only ones a page may say now.
        ring == now.lock.span?.unlock ? words.setYourOwn(now.clock(ring)) : words.setYourOwn
      }
    return Page(
      id, .above, wayOut: .close, title: title, main: PageButton("done", shared.ok, .main))
  }

  // MARK: - Another time

  private static func another(_ state: State, _ now: Snapshot) -> Page {
    Page(
      .anotherTime, .list, wayOut: .back, title: words.whenToWake,
      parts: [
        .timePicker(id: "wake", name: shared.wakeUp, value: state.other ?? base(state, now))
      ],
      main: PageButton("use", shared.continueOn, .main))
  }

  // MARK: - What a tap does

  public static func tap(
    _ input: PageInput, on page: PageID, _ state: inout State, _ now: Snapshot
  ) -> [PageStep] {
    // The next page is drawn from this moment.
    if input == .tap("choose") { state.offer = now.offer }
    if now.lock.isNight {
      return input == .leftAlone ? [.fade] : input == .tap("done") ? [.close] : []
    }
    switch input {
    case .tap("choose"): return [.go(.alarmTime)]
    case .tap("keep"): return answer(false, state.offer, now) + [.close]
    case .tap("done"): return [.close]
    case .tap("how-it-stands"): return [.go(.alarmSet)]
    case .tap("settings"): return [.ask(.systemSettings)]
    case .tap("allow"): return [.ask(.alarms)]
    case .time("wake", let time):
      state.other = time
      return []
    case .tap("use"):
      state.other = state.other ?? base(state, now)
      return [.back]
    case .choose("wake", let choice): return chose(choice, &state, now)
    case .choose("saturday", let choice): return choseSaturday(choice, &state, now)
    case .answered(.alarms, _):
      defer { state.waiting = nil }
      return state.waiting.map { carryOut($0, state.offer, now) } ?? []
    default: return []
    }
  }

  /// iPhone asks once, at the first alarm someone chooses. Either answer keeps their choice: after a no
  /// the next page says to set their own.
  static func wish(_ wish: Wish, _ state: inout State, _ now: Snapshot) -> [PageStep] {
    state.wanted = wish
    state.chosenAt = now.now
    if now.allowed[.alarms] == nil {
      state.waiting = wish
      return [.ask(.alarms)]
    }
    return carryOut(wish, state.offer, now)
  }

  private static func carryOut(_ wish: Wish, _ shown: PlanOffer?, _ now: Snapshot) -> [PageStep] {
    let steps: [PageStep] =
      switch wish {
      case .everyDay(let time): set(time, weekends: nil, now) + answer(false, shown, now)
      case .extraHour(let time, let weekend):
        set(time, weekends: weekend, now)
          + answer(shown?.steady.map { $0 == (time, weekend) } ?? false, shown, now)
      case .once(let night, let time): once(night, time, now)
      }
    return steps + [.go(.alarmSet)]
  }

  private static func set(_ time: TimeOfDay, weekends: TimeOfDay?, _ now: Snapshot) -> [PageStep] {
    [.send(.plan(.setLine(.alarm, time, ends: nil)))] + sent(.weekends(weekends))
      + usualUnlock(now)
  }

  static func once(_ night: Night, _ time: TimeOfDay?, _ now: Snapshot) -> [PageStep] {
    sent(.once(night, time)) + unlock(night, with: time, now)
      + [.send(.answer(message: PageID.saturday.rawValue, .yes))]
  }

  static func sent(_ command: AlarmCommand) -> [PageStep] {
    command.sent.map { [.send($0)] } ?? []
  }

  /// The plan's own offer of steadier mornings is answered by what they choose here.
  static func answer(_ yes: Bool, _ shown: PlanOffer?, _ now: Snapshot) -> [PageStep] {
    guard let offer = now.offer, offer.id == shown?.id, offer.steady != nil else { return [] }
    return [.send(.plan(.answer(offer.id, yes: yes)))]
  }
}

extension PlanOffer {
  var steady: (wake: TimeOfDay, weekend: TimeOfDay)? {
    if case .steadyMornings(let wake, let weekend) = change { (wake, weekend) } else { nil }
  }

}

extension Snapshot {
  func clock(_ date: Date) -> TimeOfDay {
    let parts = calendar.dateComponents([.hour, .minute], from: date)
    return TimeOfDay(parts.hour ?? 0, parts.minute ?? 0)
  }
}
