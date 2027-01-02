import Foundation
import Pages
import PlanEngine
import Promises
import Synchronization

@testable import SetupPages
@testable import StandIns

final class PlanFile: PlanStore {
  private let kept: Mutex<PlanStored>
  private let shut = Mutex(false)
  /// It's there, and iPhone won't give it.
  var isShut: Bool {
    get { shut.withLock { $0 } }
    set { shut.withLock { $0 = newValue } }
  }
  init() { kept = Mutex(.nothing) }
  init(copying other: PlanFile) { kept = Mutex(other.read()) }

  func read() -> PlanStored { isShut ? .unreadable : kept.withLock { $0 } }
  func write(_ data: Data) { kept.withLock { $0 = .data(data) } }
  func delete() { kept.withLock { $0 = .nothing } }
}

/// A new phone with the real plan on it, and someone tapping. Each tap is answered before the next, as
/// the app does it.
final class Phone {
  var calendar: Calendar { lock.calendar }
  let lock: NewLock
  let file: PlanFile
  private(set) var planner: Planner
  var own = OwnState()
  var allowed: [SystemQuestion: Bool] = [:]
  var now: Date
  /// What iPhone will answer.
  var says: [SystemQuestion: Bool] = [:]
  var chooses = 6
  /// Questions iPhone hasn't answered yet. `answer` does.
  var waitsFor: Set<SystemQuestion> = []
  var asked: [SystemQuestion] = []
  /// Every command in order, to see what was sent and when.
  var sent: [AppCommand] = []
  var page: PageID = .setup
  var state: Setup.State

  init(_ zone: String = "America/Toronto", day: Int = 6, _ hour: Int = 19, _ minute: Int = 0) async
  {
    let lock = NewLock(zone)
    self.lock = lock
    let file = PlanFile()
    self.file = file
    planner = Planner(store: file, lock: lock, calendar: { lock.calendar })
    // A Wednesday.
    now = Phone.date(day, hour, minute, lock.calendar)
    state = Setup.State(kept: SetupKept(), hasTrouble: false)
  }

  /// The same phone at the same moment, to try something else on.
  init(copying other: Phone) {
    let (lock, file) = (NewLock(copying: other.lock), PlanFile(copying: other.file))
    (self.lock, self.file) = (lock, file)
    planner = Planner(store: file, lock: lock, calendar: { lock.calendar })
    (own, allowed, says, chooses) = (other.own, other.allowed, other.says, other.chooses)
    (now, page, state) = (other.now, other.page, other.state)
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
    var all = Snapshot(
      now: now, calendar: calendar, lock: lock.status(at: now), usual: lock.usual(),
      nights: lock.nights(), plan: planner.plan(at: now), tonight: planner.tonight(night),
      offer: planner.offer(at: now), situation: planner.situation(at: now),
      facts: planner.facts(at: now), sky: .toronto, allowed: allowed, own: own)
    if !planner.canRead() { (all.planState, all.situation, all.facts) = (.unreadable, [], Facts()) }
    return all
  }

  var drawn: Page { Setup.page(page, state, snapshot) }

  /// The app starts again, and can or can't read the plan it saved.
  func restart(planIsShut: Bool) {
    file.isShut = planIsShut
    let lock = lock
    planner = Planner(store: file, lock: lock, calendar: { lock.calendar })
  }

  /// The phone lands somewhere else, and the app is opened there.
  func fly(to zone: String) async {
    lock.iPhone.live(to: now)
    lock.iPhone.calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
    lock.opened(at: now)
    await planner.settle(at: now)
  }

  /// The app was closed. It opens where they left.
  func reopen() {
    page = Setup.unfinished(snapshot).last ?? .tonight
    state = Setup.start(page, snapshot)
  }

  func tap(_ id: String) async { await put(.tap(id)) }
  /// One tap: iPhone's question about Screen Time, and after a yes its list. Of what's offered then only
  /// `turningOn` is tapped.
  func chooseApps(turningOn offers: [Offer] = []) async {
    await tap("choose")
    await pastOffers(turningOn: offers)
  }
  func pastOffers(turningOn offers: [Offer] = []) async {
    guard page == .offers else { return }
    for offer in offers { await tap(offer.rawValue) }
    await tap("offered")
  }
  func choose(_ id: String, _ choice: String) async { await put(.choose(id, choice)) }

  func put(_ input: PageInput) async {
    await carryOut(Setup.tap(input, on: page, &state, snapshot))
  }

  func carryOut(_ steps: [PageStep]) async {
    for step in steps {
      switch step {
      case .go(let next): page = next
      case .close: page = .tonight
      case .send(let command): await carryOut(command)
      case .ask(let question):
        asked.append(question)
        if !waitsFor.contains(question) { await answer(question, says[question] ?? true) }
      default: break
      }
    }
  }

  func answer(_ question: SystemQuestion, _ isYes: Bool) async {
    // iPhone never says whether they said no to Health.
    if question != .chooseApps { allowed[question] = question == .health || isYes }
    if question == .chooseApps, isYes {
      _ = await lock.send(
        .choose(AppChoice(data: chooses == 0 ? nil : Data([1]), count: chooses)), at: now)
    }
    await put(.answered(question, isYes))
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
      lock.iPhone.live(to: now)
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
      case .words(let words), .done(let words), .note(let words), .factLine(let words),
        .heading(let words):
        all.append(words.text)
      case .warning(let words, let detail, _): all += [words, detail].compactMap { $0?.text }
      case .bigTime(let above, let value, let below, _, _):
        all += [above, value, below].compactMap { $0?.text }
      case .chart(let chart):
        all += chart.series.flatMap { [$0.name.text, $0.value?.text ?? ""] }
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
