import Foundation
import PlanEngine
import Promises
import Synchronization

@testable import SetupPages
@testable import StandIns

/// A lock that begins with nothing set up and whose nights a test can write.
final class NewLock: LockPart {
  private let lock: StandInLock
  private let records = Mutex<[NightRecord]>([])
  private let commands = Mutex<[LockCommand]>([])
  private let refusals = Mutex<[LockAnswer.Refusal]>([])

  /// The stand-in keeps its person's hours until new ones come, set up or not. These are ten minutes
  /// at noon, where no test is.
  init(_ zone: String) {
    lock = StandInLock(
      Person(id: "new", asleep: .init(13), awake: .init(12, 40), from: .typed, timeZone: zone))
  }

  var sent: [LockCommand] { commands.withLock { $0 } }
  var refused: [LockAnswer.Refusal] { refusals.withLock { $0 } }
  func record(_ record: NightRecord) { records.withLock { $0.append(record) } }

  func status(at now: Date) -> LockStatus {
    let status = lock.status(at: now)
    return status.apps == 0 && usual() != nil && !status.isPaused
      ? LockStatus(.notSetUp(.apps), span: status.span, apps: 0, unlocksLeft: 3, version: 0)
      : status
  }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    commands.withLock { $0.append(command) }
    let answer = await lock.send(command, at: now)
    if case .refused(let why, _) = answer { refusals.withLock { $0.append(why) } }
    return answer
  }
  func nights() -> [NightRecord] { records.withLock { $0 } }
  func usual() -> UsualHours? { lock.usual() }
  func rules() -> NightRules { lock.rules() }
  func daytime() -> [DaytimeLock] { [] }
  func places() -> [SavedPlace] { [] }
}

extension LockStatus {
  var isPaused: Bool { if case .paused = state { true } else { false } }
}

final class PlanFile: PlanStore {
  private let kept = Mutex<PlanStored>(.nothing)
  func read() -> PlanStored { kept.withLock { $0 } }
  func write(_ data: Data) { kept.withLock { $0 = .data(data) } }
  func delete() { kept.withLock { $0 = .nothing } }
}

/// A new phone with the real plan on it, and someone tapping. Each tap is answered before the next, as
/// the app does it.
final class Phone {
  let calendar: Calendar
  let lock: NewLock
  let planner: Planner
  var own = OwnState()
  var allowed: [SystemQuestion: Bool] = [:]
  var now: Date
  /// What iPhone will answer.
  var says: [SystemQuestion: Bool] = [:]
  var chooses = 6
  var asked: [SystemQuestion] = []
  /// Every command in order, to see what was sent and when.
  var sent: [AppCommand] = []
  var page: PageID = .setup
  var state: Setup.State

  init(_ zone: String = "America/Toronto", day: Int = 6, _ hour: Int = 19, _ minute: Int = 0) async
  {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
    self.calendar = calendar
    lock = NewLock(zone)
    let held = calendar
    planner = Planner(store: PlanFile(), lock: lock, calendar: { held })
    // A Wednesday.
    now = Phone.date(day, hour, minute, calendar)
    state = Setup.State(kept: SetupKept(), hasTrouble: false)
    _ = await lock.send(.deleteEverything, at: now)
  }

  static func date(_ day: Int, _ hour: Int, _ minute: Int, _ calendar: Calendar) -> Date {
    calendar.date(
      from: DateComponents(year: 2027, month: 1, day: day, hour: hour, minute: minute))!
  }
  func go(_ day: Int, _ hour: Int, _ minute: Int = 0) {
    now = Self.date(day, hour, minute, calendar)
  }

  var snapshot: Snapshot {
    let night = Night(containing: now, in: calendar)
    return Snapshot(
      now: now, calendar: calendar, lock: lock.status(at: now), usual: lock.usual(),
      nights: lock.nights(), plan: planner.plan(at: now), tonight: planner.tonight(night),
      offer: planner.offer(at: now), situation: planner.situation(at: now),
      facts: planner.facts(at: now), sky: .toronto, allowed: allowed, own: own)
  }

  var drawn: Page { Setup.page(page, state, snapshot) }

  /// The app was closed. It opens where they left.
  func reopen() {
    page = Setup.unfinished(snapshot).last ?? .tonight
    state = Setup.start(page, snapshot)
  }

  func tap(_ id: String) async { await put(.tap(id)) }
  func choose(_ id: String, _ choice: String) async { await put(.choose(id, choice)) }

  func put(_ input: PageInput) async {
    for step in Setup.tap(input, on: page, &state, snapshot) {
      switch step {
      case .go(let next): page = next
      case .send(let command): await carryOut(command)
      case .ask(let question):
        asked.append(question)
        let answer = says[question] ?? true
        if question != .chooseApps, question != .health { allowed[question] = answer }
        if question == .chooseApps, answer {
          _ = await lock.send(.choose(AppChoice(count: chooses)), at: now)
        }
        await put(.answered(question, answer))
      default: break
      }
    }
  }

  func carryOut(_ command: AppCommand) async {
    sent.append(command)
    switch command {
    case .lock(let command): _ = await lock.send(command, at: now)
    case .plan(let command): _ = await planner.send(command, at: now)
    case .own(let command): _ = own.keepSetup(command)
    default: break
    }
  }

  // MARK: - Nights

  /// Four weeks of the same night, as Health or the step counter has them.
  func sleeps(
    _ asleep: TimeOfDay, _ awake: TimeOfDay, weekendLater: Int = 0, from: SleepDay.From = .sleep
  ) {
    let tonight = Night(containing: now, in: calendar)
    let nights = (-28..<0).compactMap { ago -> SleepDay? in
      let night = tonight.adding(ago, in: calendar)
      let later = night.isWeekend(in: calendar) ? weekendLater : 0
      return night.span(
        lock: asleep.adding(later), unlock: awake.adding(later), in: calendar
      ).map {
        SleepDay(asleep: $0.lock, wake: $0.unlock, zone: calendar.timeZone.identifier, from: from)
      }
    }
    planner.read(nights: nights, at: now)
  }

  /// So many nights with the lock, each held to the end, and whatever was offered on the way.
  func live(_ nights: Int) async -> [PlanChange] {
    var offers: [PlanChange] = []
    for _ in 0..<nights {
      let night = Night(containing: now, in: calendar)
      if let hours = lock.usual()?.byWeekday[night.weekday(in: calendar)],
        let span = night.span(lock: hours.lock, unlock: hours.unlock, in: calendar)
      {
        lock.record(.init(night: night, planned: span, start: .onTime, end: .onTime, version: 1))
      }
      now = calendar.date(byAdding: .day, value: 1, to: now)!
      await planner.settle(at: now)
      if let offer = planner.offer(at: now) { offers.append(offer.change) }
    }
    return offers
  }

  var hours: UsualHours.Hours? { lock.usual()?.byWeekday[4] }
}

extension PlanChange {
  var locksEarlier: Bool {
    switch self {
    case .earlier, .earlyStart, .clocksChange: true
    default: false
    }
  }
}

extension Page {
  /// Everything on it that can be read, for a test that looks for a sentence or a time.
  var says: [String] {
    var all = [title, lead, main?.label].compactMap { $0?.text } + others.map(\.label.text)
    for part in parts {
      switch part {
      case .words(let words), .note(let words), .heading(let words): all.append(words.text)
      case .warning(let words, let detail, _): all += [words, detail].compactMap { $0?.text }
      case .card(let card):
        all += [card.label, card.title, card.detail].compactMap { $0?.text }
      case .rows(let rows):
        all += rows.flatMap { [$0.time, $0.name, $0.detail].compactMap { $0?.text } }
      case .steppers(let steppers): all += steppers.flatMap { [$0.name.text, $0.value.text] }
      case .choices(_, let choices, _, _): all += choices.map(\.name.text)
      case .bullets(let some), .steps(let some): all += some.map(\.text)
      case .windows(_, let some, _, _): all += some.map(\.name.text)
      case .widget(let message, _): all += [message.title, message.detail].compactMap { $0?.text }
      case .button(let button): all.append(button.label.text)
      default: break
      }
    }
    return all.map { $0.replacingOccurrences(of: "\u{a0}", with: " ") }
  }
}
