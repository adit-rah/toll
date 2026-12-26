import Foundation
import Promises
import StandIns

/// Makes the parts of one phone for one person, with the outbox their reminders must go through.
public typealias MakeRig = @Sendable (Person, RecordingOutbox) -> any Rig

public enum Lives {
  /// Runs lives 0 up to `count`, several at once, and returns what broke, by life.
  public static func run(
    _ count: Int, days: Int = 60, also: [Int] = [], rig: @escaping MakeRig
  ) async -> [Violation] {
    let numbers = Array(0..<count) + also.filter { $0 >= count }
    let atOnce = ProcessInfo.processInfo.activeProcessorCount
    return await withTaskGroup(of: (Int, [Violation]).self) { group in
      var found: [Int: [Violation]] = [:]
      for (place, number) in numbers.enumerated() {
        if place >= atOnce, let done = await group.next() { found[done.0] = done.1 }
        group.addTask { (number, await run(Life(number: number), days: days, rig: rig)) }
      }
      for await done in group { found[done.0] = done.1 }
      return found.keys.sorted().flatMap { found[$0] ?? [] }
    }
  }

  public static func run(_ life: Life, days: Int = 60, rig: MakeRig) async -> [Violation] {
    let outbox = RecordingOutbox()
    var walk = Walk(life: life, outbox: outbox, rig: rig(life.person, outbox))
    walk.faults.seed = life.number
    for number in 0..<days { await walk.day(number) }
    walk.judgeSent(upTo: walk.last)
    return walk.faults.all
  }
}

/// One life under way.
private struct Walk {
  let life: Life
  let outbox: RecordingOutbox
  let rig: any Rig
  var dice: Dice
  var calendar: Calendar
  var faults = Faults()
  var locks = LockWatch()
  var messages = MessageWatch()
  var sent = SentWatch()
  /// The battery is dead until then, or iPhone has taken access away until then.
  var deadUntil: Date?
  var accessBack: Date?
  var last = Date.distantPast
  /// What the lock last answered at `last`, until something changes it.
  var latest: LockStatus?
  var plans: (night: Night, plan: Plan?, tonight: Tonight?)?

  init(life: Life, outbox: RecordingOutbox, rig: any Rig) {
    self.life = life
    self.outbox = outbox
    self.rig = rig
    dice = Dice(seed: UInt64(life.number) &* 31 &+ 7)
    calendar = life.person.calendar
  }

  mutating func day(_ number: Int) async {
    let night = life.start.adding(number, in: calendar)
    var today = Proof.day(night, life.person, calendar, &dice)
    guard let first = today.first?.at else { return }
    func sometime() -> Date { first.addingTimeInterval(Double(dice.roll(1440)) * 60) }
    if dice.chance(Numbers.restart) { today.append(.init(at: sometime(), act: .phone(.restarted))) }
    if dice.chance(Numbers.deadBattery) {
      today.append(.init(at: sometime(), act: .batteryDies(hours: 1 + dice.roll(14))))
    }
    if dice.chance(Numbers.travel) {
      today.append(.init(at: sometime(), act: .phone(.moved(dice.pick(Life.zones)))))
    }
    if dice.chance(Numbers.accessOff) {
      today.append(.init(at: sometime(), act: .phone(.access(false))))
    }
    for happening in today.sorted(by: { $0.at < $1.at }) { await handle(happening) }
  }

  private mutating func handle(_ happening: Happening) async {
    // A trip west can make the next day's first hour earlier than now. Time only goes forward.
    let now = max(happening.at, last.addingTimeInterval(1))
    if let until = deadUntil {
      guard now >= until else { return }
      deadUntil = nil
      await tell(.restarted, at: now)
    }
    if let back = accessBack, now >= back {
      accessBack = nil
      outbox.set(allowed: true)
      await tell(.access(true), at: now)
    }
    // The timers that would have fired since the last thing that happened.
    for _ in 0..<4 {
      guard let due = nextTimer(), due < now else { break }
      judgeSent(upTo: due)
      await tell(.woke, at: due)
      await look(at: due)
    }
    judgeSent(upTo: now)
    last = now
    outbox.set(now: now)

    if case .look = happening.act {
    } else {
      faults.step("\(now.ISO8601Format()) \(calendar.timeZone.identifier) \(happening.act)")
    }
    switch happening.act {
    case .look: break
    case .batteryDies(let hours):
      deadUntil = now.addingTimeInterval(Double(hours) * 3600)
      return
    case .phone(let event):
      if case .moved(let zone) = event, let zone = TimeZone(identifier: zone) {
        calendar.timeZone = zone
        plans = nil
      }
      if case .access(false) = event {
        accessBack = now.addingTimeInterval(Double(1 + dice.roll(40)) * 3600)
        outbox.set(allowed: false)
        locks.released()
      }
      await tell(event, at: now)
    case .tap(let tap):
      if let command = command(tap, at: now) { await send(command, at: now) }
    case .twoTaps(let one, let other):
      if let a = command(one, at: now), let b = command(other, at: now) {
        let lock = rig.lock
        async let first = lock.send(a, at: now)
        async let second = lock.send(b, at: now)
        let answers = await (first, second)
        heard(a, answers.0, at: now)
        heard(b, answers.1, at: now)
        await tell(.woke, at: now)
      }
    }
    await look(at: now)
  }

  mutating func judgeSent(upTo now: Date) {
    let lock = rig.lock
    sent.see(
      outbox.deliveries, upTo: now, lock: { lock.status(at: $0) },
      situation: life.person.situation, calendar: calendar, who: life.name, &faults)
  }

  /// The next moment the lock itself says something changes.
  private func nextTimer() -> Date? {
    let status = latest ?? rig.lock.status(at: last)
    var due = [status.span?.lock, status.span?.unlock]
    if case .unlocked(_, let again) = status.state { due.append(again) }
    if case .waiting(let opens) = status.state { due.append(opens) }
    return due.compactMap { $0?.addingTimeInterval(1) }.filter { $0 > last }.min()
  }

  private mutating func command(_ tap: Tap, at now: Date) -> LockCommand? {
    tap.command(rig.lock.status(at: now).span, now, &dice)
  }

  private mutating func heard(_ command: LockCommand, _ answer: LockAnswer, at now: Date) {
    faults.step("  \(command) -> \(answer.status.state), \(Walk.hours(answer.status.span))")
    locks.asked(command, answer, at: now)
  }

  private static func hours(_ span: Span?) -> String {
    span.map { "\($0.lock.ISO8601Format()) to \($0.unlock.ISO8601Format())" } ?? "no lock"
  }

  private mutating func send(_ command: LockCommand, at now: Date) async {
    let answer = await rig.lock.send(command, at: now)
    heard(command, answer, at: now)
    locks.see(answer.status, at: now, who: life.name, &faults)
    await tell(.woke, at: now)
  }

  private mutating func tell(_ event: PhoneEvent, at now: Date) async {
    outbox.set(now: now)
    latest = nil
    await rig.happened(event, at: now, calendar: calendar)
  }

  private mutating func look(at now: Date) async {
    last = max(last, now)
    let status = rig.lock.status(at: now)
    latest = status
    locks.see(status, at: now, who: life.name, &faults)
    guard let part = rig.messages else { return }
    let snapshot = snapshot(status, at: now)
    let shown = part.message(for: snapshot)?.message
    let question = part.question(for: snapshot)?.message
    messages.see(
      shown: shown, question: question, night: status.isNight, situation: life.person.situation,
      at: now, calendar: calendar, who: life.name, &faults)
    if let question, dice.chance(500) {
      await part.answered(question.id, dice.pick([.yes, .notNow, .no, .ignored]), at: now)
    }
  }

  private mutating func snapshot(_ status: LockStatus, at now: Date) -> Snapshot {
    let night = Night(containing: now, in: calendar)
    if plans?.night != night {
      plans = (night, rig.plan.plan(at: now), rig.plan.tonight(night))
    }
    return Snapshot(
      now: now, calendar: calendar, lock: status, usual: rig.lock.usual(), plan: plans?.plan,
      tonight: plans?.tonight, offer: rig.plan.offer(at: now),
      situation: life.person.situation, sky: .toronto,
      would: { [lock = rig.lock] in lock.would($0, at: now) })
  }
}
