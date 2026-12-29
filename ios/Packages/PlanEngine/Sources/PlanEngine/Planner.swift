import Foundation
import Promises
import Synchronization

/// The plan. It works out every time and why, and never moves the lock: it asks, and on a yes sends
/// the lock a command and shows what the lock answered.
public final class Planner: PlanPart {
  let lock: any LockPart
  let calendar: @Sendable () -> Calendar
  private let store: any PlanStore
  let kept: Mutex<Loaded>

  public init(
    store: any PlanStore, lock: any LockPart, calendar: @escaping @Sendable () -> Calendar
  ) {
    self.lock = NotedLock(lock)
    // Nights are counted on the Gregorian calendar, whatever the phone shows.
    self.calendar = {
      var counting = Calendar(identifier: .gregorian)
      counting.timeZone = calendar().timeZone
      return counting
    }
    self.store = store
    kept = Mutex(Loaded.from(store.read()))
  }

  func remember(_ undo: Undo) {
    kept.withLock { $0.undo = undo }
  }

  /// The last change that can be taken back, which it can only be once.
  func takeUndo() -> Undo? {
    kept.withLock {
      let last = $0.undo
      $0.undo = nil
      return last
    }
  }

  /// Runs `body` on the state as it is at `now`, and saves what changed.
  func read<T>(at now: Date, _ body: (inout Moment) -> T) -> T {
    look(at: now, keeps: true, body)
  }

  /// For a night that may be days away. What would be noted down then hasn't happened yet, so none of
  /// it is kept: a check made early would be the only one that week gets.
  private func peek<T>(at then: Date, _ body: (inout Moment) -> T) -> T {
    look(at: then, keeps: false, body)
  }

  private func look<T>(at now: Date, keeps: Bool, _ body: (inout Moment) -> T) -> T {
    let calendar = calendar()
    let hours = lock.usual()
    let records = lock.nights()
    return kept.withLock { kept in
      again(&kept)
      var state = kept.state
      let checked = kept.nights(of: state.days)
      observe(&state, now: now, calendar: calendar, hours: hours, records: records, read: checked)
      var moment = Moment(
        state: state, now: now, calendar: calendar, hours: hours, records: records, read: checked,
        careful: !kept.readable)
      let out = body(&moment)
      if keeps, moment.state != kept.state || kept.isUnsaved {
        kept.state = moment.state
        if kept.writable { kept.isUnsaved = !store.write(PlanContents(kept.state)) }
      }
      return out
    }
  }

  /// False when the file on disk is there and can't be read, so it is never written over.
  var writable: Bool {
    kept.withLock {
      again(&$0)
      return $0.writable
    }
  }

  func deleteCopies() { store.deleteCopies() }

  /// Deletes a file that can't be read, without reading or saving over it. True if there was one.
  func deleteUnreadable() -> Bool {
    kept.withLock {
      guard !$0.readable else { return false }
      store.delete()
      $0 = Loaded()
      return true
    }
  }

  /// A file that couldn't be read is tried again every time until it can.
  private func again(_ kept: inout Loaded) {
    guard !kept.readable else { return }
    let found = Loaded.from(store.read())
    if found.readable { kept = found }
  }

  /// What the passing of time changes by itself.
  private func observe(
    _ state: inout State, now: Date, calendar: Calendar, hours: UsualHours?,
    records: [NightRecord], read: [CleanNight]
  ) {
    let night = Night(containing: now, in: calendar)
    state.takeSafeValues(at: now, on: night, hours: hours, in: calendar)
    let zone = calendar.timeZone.identifier
    // Another name for the same clock is not a new one.
    if let held = state.zone.flatMap(TimeZone.init(identifier:)),
      held.secondsFromGMT(for: now) != calendar.timeZone.secondsFromGMT(for: now)
    {
      state.zoneChanged = night
    }
    state.zone = zone
    guard let week = hours?.weeknight else { return }
    // Worked out only when something needs it, since most calls don't.
    func moment() -> Moment {
      Moment(state: state, now: now, calendar: calendar, hours: hours, records: records, read: read)
    }
    // A lock that was there before the plan is one they agreed to.
    if state.started == nil {
      state.moves.reference = moment().times?.asleep
      state.started = night
      state.history.append(.init(at: now, what: .started(lock: week.lock), after: week.lock))
    }
    let byHand = hours?.byWeekday.values.contains { $0.byHand } == true
    if byHand, state.waits.handLock != week.lock {
      state.waits.handLock = week.lock
      state.waits.lockByHand = night
      state.moves.forgetBaseline()
    }
    if let started = state.started {
      var long = state.long ?? LongLook()
      long.keep(
        read, started: started, since: state.since, tonight: night, odd: state.isOdd,
        calendar: calendar)
      if long != LongLook() { state.long = long }
    }
    // Each week's check is made once, the first time the week is looked at.
    guard let sunday = Review.sunday(at: now, in: calendar), state.moves.verdict?.review != sunday,
      let started = state.started, sunday > started
    else { return }
    if state.moves.steps < Numbers.checkEvery, state.moves.holdUntil == nil {
      // Nothing has moved far enough to check, and a step taken this week is checked next week.
      state.moves.verdict = .init(review: sunday, failed: false, holding: false)
    } else if let review = Review(moment()) {
      review.record(review.check(), in: &state.moves)
    }
  }

  public func plan(at now: Date) -> Plan? { read(at: now) { $0.plan() } }

  public func canRead() -> Bool {
    kept.withLock {
      again(&$0)
      return $0.readable
    }
  }

  public func tonight(_ night: Night) -> Tonight? {
    let calendar = calendar()
    guard let noon = Clock.date(day: night, at: .init(12), in: calendar) else { return nil }
    // The lock is asked shortly before the usual time: at noon, someone who sleeps by day may still
    // be in the night before.
    let usual = lock.usual()?.byWeekday[night.weekday(in: calendar)].flatMap {
      night.span(lock: $0.lock, unlock: $0.unlock, in: calendar)
    }
    let early = usual?.lock.addingTimeInterval(Double(-Numbers.mostBeforeUsual * 60))
    let span = lock.status(at: max(noon, early ?? noon)).span
    return peek(at: noon) { $0.tonight(night, span: span) }
  }

  public func offer(at now: Date) -> PlanOffer? { read(at: now) { Offers.now($0) } }

  public func holdingStill(at now: Date) -> HoldingStill? { read(at: now) { $0.holdingStill() } }

  public func situation(at now: Date) -> Situation { read(at: now) { $0.situation } }

  public func justTheLockChoice() -> Bool? {
    kept.withLock {
      again(&$0)
      guard $0.readable, !$0.state.unsure.contains(.justTheLock) else { return nil }
      return $0.state.answers.justTheLock ?? false
    }
  }

  public func history() -> [PlanEvent] {
    kept.withLock {
      again(&$0)
      return $0.state.history.reversed()
    }
  }

  public func questions(at now: Date) -> [PlanQuestion] { read(at: now) { $0.questions() } }

  public func facts(at now: Date) -> Facts { read(at: now) { $0.facts() } }

  public func healthAnswer() -> HealthAnswer {
    kept.withLock {
      again(&$0)
      if !$0.readable || $0.state.unsure.contains(.health) { return .careful }
      return $0.state.answers.healthAnswer
    }
  }

  /// "Go outside" reads "Open the curtains" for someone who can't get outside.
  public func opensCurtains() -> Bool {
    kept.withLock {
      again(&$0)
      // Nobody is told to go outside who may not be able to.
      return !$0.readable || $0.state.answers.outside == false
    }
  }

  /// Every night the phone has, as it reads them now. Reading nothing changes nothing, because a
  /// locked phone and a refusal both look like that.
  public func read(nights: [SleepDay], at now: Date) {
    guard !nights.isEmpty else { return }
    let oldest = now.addingTimeInterval(Double(-Numbers.keptNights) * 86_400)
    let kept = nights.filter { $0.wake > oldest && $0.wake <= now }
      .sorted { ($0.asleep, $0.wake, $0.zone) < ($1.asleep, $1.wake, $1.zone) }
    read(at: now) { moment in
      let forgotten = moment.state.forgotAt ?? .distantPast
      moment.state.days = kept.filter { $0.asleep > forgotten }
    }
  }

  public func nightsRead() -> [SleepDay] {
    kept.withLock {
      again(&$0)
      return $0.readable ? $0.state.days : []
    }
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
    backTo = nil
    holdUntil = nil
    sooner = nil
    verdict = nil
    saidAsFar = false
  }
}
