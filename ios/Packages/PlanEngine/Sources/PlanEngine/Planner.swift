import Foundation
import Promises
import Synchronization

/// The plan. It works out every time and why, and never moves the lock: it asks, and on a yes sends
/// the lock a command and shows what the lock answered.
public final class Planner: PlanPart {
  let lock: any LockPart
  let calendar: @Sendable () -> Calendar
  private let store: any PlanStore
  private let kept: Mutex<Loaded>

  public init(
    store: any PlanStore, lock: any LockPart, calendar: @escaping @Sendable () -> Calendar
  ) {
    self.lock = lock
    self.calendar = calendar
    self.store = store
    kept = Mutex(Loaded.from(store.read()))
  }

  /// Runs `body` on the state as it is at `now`, and saves what changed.
  func read<T>(at now: Date, _ body: (inout Moment) -> T) -> T {
    let calendar = calendar()
    let hours = lock.usual()
    let records = lock.nights()
    return kept.withLock { kept in
      var state = kept.state
      observe(&state, now: now, calendar: calendar, hours: hours, records: records)
      var moment = Moment(
        state: state, now: now, calendar: calendar, hours: hours, records: records)
      let out = body(&moment)
      if moment.state != kept.state {
        kept.state = moment.state
        if kept.writable, let data = kept.state.encoded { store.write(data) }
      }
      return out
    }
  }

  /// False when the file on disk is there and can't be read, so it is never written over.
  var writable: Bool { kept.withLock { $0.writable } }

  func allowWriting() { kept.withLock { $0.writable = !$0.newer } }

  /// What the passing of time changes by itself.
  private func observe(
    _ state: inout State, now: Date, calendar: Calendar, hours: UsualHours?,
    records: [NightRecord]
  ) {
    let night = Night(containing: now, in: calendar)
    let zone = calendar.timeZone.identifier
    if let held = state.zone, held != zone { state.zoneChanged = night }
    state.zone = zone
    let moment = Moment(
      state: state, now: now, calendar: calendar, hours: hours, records: records)
    guard let week = moment.weeknight else { return }
    // A lock that was there before the plan is one they agreed to.
    if state.started == nil {
      state.started = night
      state.moves.reference = moment.times?.asleep
      state.history.append(.init(at: now, what: .started(lock: week.lock)))
    }
    let byHand = moment.hours?.byWeekday.values.contains { $0.byHand } == true
    if byHand, state.waits.handLock != week.lock {
      state.waits.handLock = week.lock
      state.waits.lockByHand = night
      state.moves.forgetBaseline()
    }
    if let review = Review(
      Moment(state: state, now: now, calendar: calendar, hours: hours, records: records))
    {
      review.record(review.check(), in: &state.moves)
    }
  }

  public func plan(at now: Date) -> Plan? { read(at: now) { $0.plan() } }

  public func tonight(_ night: Night) -> Tonight? {
    guard let noon = Clock.date(day: night, at: .init(12), in: calendar()) else { return nil }
    let span = lock.status(at: noon).span
    return read(at: noon) { $0.tonight(night, span: span) }
  }

  public func offer(at now: Date) -> PlanOffer? { read(at: now) { Offers.now($0) } }

  public func holdingStill(at now: Date) -> HoldingStill? { read(at: now) { $0.holdingStill() } }

  public func situation(at now: Date) -> Situation { read(at: now) { $0.situation } }

  public func history() -> [PlanEvent] { kept.withLock { $0.state.history.reversed() } }

  /// The questions whose answers would change the plan now, the one that matters most first.
  public func questions(at now: Date) -> [PlanQuestion] { read(at: now) { $0.questions() } }

  public func facts(at now: Date) -> Facts { read(at: now) { $0.facts() } }

  /// "Go outside" reads "Open the curtains" for someone who can't get outside.
  public func opensCurtains() -> Bool { kept.withLock { $0.state.answers.outside == false } }

  /// Every night the phone has, as it reads them now. Reading nothing changes nothing, because a
  /// locked phone and a refusal both look like that.
  public func read(nights: [SleepDay], at now: Date) {
    guard !nights.isEmpty else { return }
    let oldest = now.addingTimeInterval(Double(-Numbers.keptNights) * 86_400)
    let kept = nights.filter { $0.wake > oldest && $0.wake <= now }
      .sorted { ($0.asleep, $0.wake, $0.zone) < ($1.asleep, $1.wake, $1.zone) }
    read(at: now) { $0.state.days = kept }
  }

  /// The end of tonight's last event and the start of tomorrow's first. Times only.
  public func calendarTimes(lastEnd: Date?, firstStart: Date?, at now: Date) {
    read(at: now) {
      $0.state.event = .init(night: $0.night, lastEnd: lastEnd, firstStart: firstStart)
    }
  }
}

extension State.Moves {
  /// The times the checks compare against no longer mean anything.
  mutating func forgetBaseline() {
    steps = 0
    baseAsleep = nil
    baseLock = nil
    holdUntil = nil
    sooner = nil
    verdict = nil
  }
}
