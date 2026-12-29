import Foundation
import Promises

extension Planner {
  public func send(_ command: PlanCommand, at now: Date) async -> PlanAnswer {
    // Before anything reads it: these two are the person asking for it to go.
    if command == .startOver || command == .forgetEverything, deleteUnreadable() { return .done }
    let before = kept.withLock { $0.state }
    let answer = await run(command, at: now)
    // Whatever they just said may mean something agreed earlier no longer should happen.
    await takeBack(at: now)
    kept.withLock { if $0.state != before { $0.last = (before, $0.state) } }
    return answer
  }

  /// Only while nothing else has changed since. After that the lock's own hours are what's read anyway.
  public func lockRefused(_ command: LockCommand, at now: Date) {
    guard let last = kept.withLock({ $0.last }) else { return }
    kept.withLock { ($0.undo, $0.last) = (nil, nil) }
    read(at: now) { if $0.state == last.after { $0.state = last.before } }
  }

  private func run(_ command: PlanCommand, at now: Date) async -> PlanAnswer {
    guard writable else { return .notApplied(.readOnly) }
    // A calendar's week comes by itself. Nobody asked for anything.
    if case .calendarWeek(let days) = command { return calendarWeek(days, at: now) }
    // Anything asked after a change puts it beyond taking back.
    let last = takeUndo()
    switch command {
    case .undo: return await undo(last, at: now)
    case .answer(let id, let yes): return await answer(id, yes: yes, at: now)
    case .setLine(let kind, let time, let ends):
      return await remembering(kind, at: now) {
        await setLine(kind, time, ends: ends, at: now)
      }
    case .remove(let kind):
      guard kind != .lock, kind != .unlock else { return .notApplied(.notSetUp) }
      return await remembering(kind, at: now) {
        read(at: now) { $0.change(kind, removed: true) }
        return .done
      }
    case .add(let kind):
      return await remembering(kind, at: now) {
        read(at: now) { $0.change(kind, removed: false) }
        return .done
      }
    case .told(let question, let values): return await told(question, values, at: now)
    case .set(.ramadan, false):
      if let why = await endRamadan(at: now) { return .notApplied(why) }
      read(at: now) { $0.endHeld(.ramadan) }
    case .set(.shifts, false):
      if let why = await endShifts(at: now) { return .notApplied(why) }
      read(at: now) { $0.set(.shifts, false) }
    case .set(.somethingBig, false):
      read(at: now) {
        $0.endHeld(.somethingBig)
        $0.state.big = nil
      }
    case .set(let situation, let on): read(at: now) { $0.set(situation, on) }
    case .comingUp(let first, let last): return comingUp(first, last, at: now)
    case .calendarWeek: break
    case .dontWait: return dontWait(at: now)
    case .ramadan(let times): return await fast(times, at: now)
    case .shifts(let shifts): return await work(shifts, at: now)
    case .restored(let justTheLock):
      guard kept.withLock({ $0.isNew }) else { return .done }
      read(at: now) { $0.restored(justTheLock: justTheLock) }
    case .usualTimes(let asleep, let awake, let weekend):
      read(at: now) {
        let times = Usual.Times(asleep: asleep, awake: awake)
        var typed = $0.state.typed ?? .init(week: $0.times ?? times)
        if weekend { typed.weekend = times } else { typed.week = times }
        $0.state.typed = typed
        $0.state.lockTimes = nil
        $0.state.unsure.subtract([.typed, .lockTimes])
      }
      return await agreeAndNote(at: now)
    case .lockTimes(let hours): return await use(hours, at: now)
    case .notIll(let night):
      guard night < Night(containing: now, in: calendar()) else { return .expired }
      read(at: now) { $0.state.wasNotIll(on: night, in: $0.calendar) }
    case .forget(let fact):
      read(at: now) { $0.forget(fact) }
      // After the write, which may just have made one.
      deleteCopies()
    case .forgetEverything:
      if let why = await endTheirTimes(at: now) { return .notApplied(why) }
      read(at: now) { $0.forgetEverything() }
      deleteCopies()
    case .startOver:
      if let why = await endTheirTimes(at: now) { return .notApplied(why) }
      read(at: now) {
        var fresh = State()
        fresh.answers = $0.state.answers
        fresh.days = $0.state.days
        fresh.history = $0.state.history
        fresh.situations = $0.state.situations
        fresh.unsure = $0.state.unsure.filter { $0.question != nil }
        fresh.since = $0.state.since
        // Nights with the plan in use are never taken for the ones before it.
        fresh.long = $0.state.long ?? LongLook()
        fresh.forgotAt = $0.state.forgotAt
        fresh.earlyWake = $0.state.earlyWake
        fresh.zone = $0.state.zone
        fresh.big = $0.state.big
        fresh.started = $0.night
        $0.state = fresh
      }
      return await agree(at: now)
    }
    return .done
  }

  /// Lock times of their own. What they said about their sleep stays.
  private func use(_ hours: UsualHours, at now: Date) async -> PlanAnswer {
    // An empty set takes them back, and the lock follows their sleep again. With no sleep times it
    // keeps the hours it has.
    if hours.byWeekday.isEmpty {
      read(at: now) { $0.state.lockTimes = nil }
      return await agreeAndNote(at: now)
    }
    let before: State = read(at: now) {
      let before = $0.state
      $0.state.lockTimes = hours
      $0.state.unsure.subtract([.typed, .lockTimes])
      return before
    }
    let answer = await agreeAndNote(at: now, chosen: true)
    // A lock the phone won't take isn't kept. One in the day waits for "I sleep in the day".
    if case .notApplied = answer { read(at: now) { $0.state = before } }
    return answer
  }

  /// The same for times they just gave, which go on the list once there's a plan to change.
  private func agreeAndNote(at now: Date, chosen: Bool = false) async -> PlanAnswer {
    let before: UsualHours? = read(at: now) { $0.state.started == nil ? nil : $0.hours }
    let answer = await agree(at: now, chosen: chosen)
    if answer == .done, let before { read(at: now) { $0.noteOwnTimes(since: before) } }
    return answer
  }

  /// The times they agreed to go to the lock. A lock that would start in the day is asked about first.
  /// While Ramadan or shifts hold the lock, times worked out from sleep are for after them. Lock
  /// times someone chose take the lock now, and stay after.
  private func agree(at now: Date, chosen: Bool = false) async -> PlanAnswer {
    let found: (UsualHours?, Bool, UsualHours?) = read(at: now) {
      ($0.proposed, $0.state.answers.sleepsInDay == true, $0.hours)
    }
    guard let hours = found.0 else { return .notApplied(.notSetUp) }
    if !found.1, hours.byWeekday.values.contains(where: { $0.lock.isInDay }) {
      return .needsANewTime(.lock)
    }
    let held: Bool = read(at: now) { $0.state.holdsTheLock }
    if chosen || !held, let refusal = await apply([.setUsual(hours)], at: now) {
      return .notApplied(refusal)
    }
    read(at: now) {
      $0.state.keepForAfter(hours)
      // New times are no answer to "go back": an earlier night stays refused.
      let wentBack = $0.state.moves.wentBack
      $0.state.moves = .init()
      $0.state.moves.wentBack = wentBack
      $0.state.moves.reference = $0.times?.asleep
    }
    return .done
  }

  /// Nil when the lock took every command.
  private func apply(_ commands: [LockCommand], at now: Date) async -> LockAnswer.Refusal? {
    for command in commands {
      if case .setUsual(let hours) = command {
        if let why = await move(to: hours, at: now) { return why }
      } else if case .refused(let why, _) = await lock.send(command, at: now) {
        return why
      }
    }
    return nil
  }

  private func answer(_ id: PlanOffer.ID, yes: Bool, at now: Date) async -> PlanAnswer {
    // Claimed before the lock is asked, so two taps can't move it twice.
    let claim: (PlanOffer, State, [LockCommand])? = read(at: now) { moment in
      guard let offer = Offers.now(moment), offer.id == id else { return nil }
      let before = moment.state
      let commands = yes ? moment.commands(for: offer.change) : []
      moment.settle(offer, yes: yes)
      return (offer, before, commands)
    }
    guard let (offer, before, commands) = claim else { return .expired }
    if let refusal = await apply(commands, at: now) {
      read(at: now) { $0.state = before }
      return .notApplied(refusal)
    }
    guard yes else { return .done }
    if case .earlyStart = offer.change { read(at: now) { $0.state.sentEarlier = $0.night } }
    let lost: PlanLineKind? = read(at: now) { $0.lineAfterLock() }
    if case .oneWeekday = offer.change { return .done }
    return lost.map { .needsANewTime($0) } ?? .done
  }

  private func setLine(_ kind: PlanLineKind, _ time: TimeOfDay, ends: TimeOfDay?, at now: Date)
    async -> PlanAnswer
  {
    guard kind == .lock || kind == .unlock else {
      return read(at: now) { $0.setByHand(kind, time, ends: ends) }
    }
    let change: (UsualHours?, UsualHours?) = read(at: now) {
      guard let hours = $0.hours ?? $0.proposed, let week = $0.weeknight ?? hours.byWeekday[1]
      else { return (nil, nil) }
      var new = hours
      for (day, held) in hours.byWeekday where held == week {
        var held = held
        if kind == .lock { held.lock = time } else { held.unlock = time }
        held.byHand = true
        new.byWeekday[day] = held
      }
      return (new, hours)
    }
    guard let hours = change.0 else { return .notApplied(.notSetUp) }
    if let refusal = await apply([.setUsual(hours)], at: now) { return .notApplied(refusal) }
    if kind == .lock { keepByHand(lock: time, at: now) }
    return read(at: now) {
      if kind == .lock {
        $0.state.waits.lockByHand = $0.night
        $0.state.waits.handLock = time
        $0.state.moves.forgetBaseline()
        $0.state.moves.reference = $0.times?.asleep
      } else {
        $0.state.waits.wakeByHand = $0.night
      }
      let old = change.1?.weeknight
      $0.note(
        .byHand(kind, time), before: kind == .lock ? old?.lock : old?.unlock, after: time,
        why: .theyChose)
      return $0.lineAfterLock().map { .needsANewTime($0) } ?? .done
    }
  }

  private func told(_ question: String, _ values: [String], at now: Date) async -> PlanAnswer {
    guard let question = PlanQuestion(rawValue: question) else { return .expired }
    if question == .start {
      guard lock.usual() == nil else { return .done }
      return await agree(at: now)
    }
    if question == .notWorking, values.first == "tooEarly" {
      let (later, old): (UsualHours?, TimeOfDay?) = read(at: now) {
        ($0.hours.map { $0.shifted(by: Numbers.step) }, $0.weeknight?.lock)
      }
      guard let later else { return .notApplied(.notSetUp) }
      if let refusal = await apply([.setUsual(later)], at: now) { return .notApplied(refusal) }
      read(at: now) {
        $0.state.moves.earlier = max(0, $0.state.moves.earlier - Numbers.step)
        $0.state.moves.forgetBaseline()
        // They said an earlier night was too early, so none is offered again.
        $0.state.moves.wentBack = true
        $0.state.waits.quiet(until: $0.night.adding(Numbers.quietAfterMove, in: $0.calendar))
        if let week = later.byWeekday[1] {
          $0.note(.byHand(.lock, week.lock), before: old, after: week.lock, why: .theyChose)
        }
      }
      return .done
    }
    read(at: now) { $0.heard(question, values) }
    if question == .sleepsInDay, values.first == "yes", lock.usual() == nil {
      return await agree(at: now)
    }
    return .done
  }

  // Only `settle` and `takeBack` send the lock anything nobody tapped. Both send nothing once someone
  // has chosen anything for tonight.

  /// Tonight's lock is still to come, and nothing has skipped or paused it.
  private func isStillToCome(_ status: LockStatus, tonight: Night, at now: Date) -> Bool {
    guard status.state == .open, let lock = status.span?.lock, lock > now else { return false }
    if case .pause = status.waiting { return false }
    return Night(containing: lock, in: calendar()) == tonight
  }

  /// Before they're forgotten: what's on the lock from them comes off first, or nothing is.
  private func endTheirTimes(at now: Date) async -> LockAnswer.Refusal? {
    if let why = await endRamadan(at: now) { return why }
    return await endShifts(at: now)
  }

  /// The clock steps that were agreed to reach the lock on the night itself. Call it when the app runs.
  public func settle(at now: Date) async {
    await ramadanStep(at: now)
    await takeBack(at: now)
    let step: (Span, Night)? = read(at: now) { moment in
      // Once a night: if they've since gone back to their own time, that stands.
      guard moment.state.sentEarlier != moment.night else { return nil }
      return moment.clockStepTonight().map { ($0, moment.night) }
    }
    guard let (span, night) = step else { return }
    let status = lock.status(at: now)
    guard status.tonight == nil, isStillToCome(status, tonight: night, at: now),
      await apply([.tonight(span)], at: now) == nil
    else { return }
    read(at: now) { $0.state.sentEarlier = $0.night }
  }

  /// Drops agreed earlier locks that no longer pass: the clock steps still to come, and tonight's.
  private func takeBack(at now: Date) async {
    let status = lock.status(at: now)
    let undo: Bool = read(at: now) { moment in
      guard !moment.mayLockEarlier || !moment.state.answers.healthAnswer.mayOfferEarlierNapOrTest
      else { return false }
      let sent = moment.state.sentEarlier == moment.night
      moment.state.clocks = nil
      moment.state.sentEarlier = nil
      if let change = moment.state.tonight?.change, moment.locksEarlier(change) {
        moment.state.tonight = nil
      }
      // Only if tonight is still earlier than usual: a later time of their own stays.
      // Only the plan's own change, and only if it's still earlier than usual.
      guard sent, status.tonight == .planned, isStillToCome(status, tonight: moment.night, at: now),
        let usual = Offers.usualSpan(moment.night, moment), let lock = status.span?.lock
      else { return false }
      return lock < usual.lock
    }
    if undo { _ = await lock.send(.useUsualTonight, at: now) }
  }
}
