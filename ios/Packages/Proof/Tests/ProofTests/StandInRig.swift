import Foundation
@_spi(SafetyCheck) import Promises
import Proof
import StandIns
import Synchronization

/// What a test can break, one at a time.
enum Fault: Sendable, Equatable {
  case staysLocked, forgetsToRelock, locksTooLong, asksTwice, remindsTwice, friendsFlood
  case ringsAtNight, asksAtNight, talksSleep, endsEarly, endsLater
}

/// The stand-in lock, replaced when the phone changes its time zone, with a fault planted around it.
/// A lock that's on when the zone changes is left to the old one until the time it said.
final class MovingLock: LockPart {
  private struct Kept {
    var lock: StandInLock
    /// The lock of the zone just left, while what it had on runs out.
    var old: (lock: StandInLock, until: Date)?
    var person: Person
    /// The lock seen on, which a faulty lock won't let go of.
    var seen: LockStatus?
    var restarted = false
  }
  private let kept: Mutex<Kept>
  private let fault: Fault?

  init(_ person: Person, fault: Fault? = nil) {
    kept = Mutex(Kept(lock: StandInLock(person), person: person))
    self.fault = fault
  }

  private var lock: StandInLock { kept.withLock { $0.lock } }
  private func lock(at now: Date) -> StandInLock {
    kept.withLock { kept in
      if let old = kept.old, now < old.until { old.lock } else { kept.lock }
    }
  }
  func usual() -> UsualHours? { lock.usual() }
  func rules() -> NightRules { lock.rules() }
  func daytime() -> [DaytimeLock] { lock.daytime() }
  func places() -> [SavedPlace] { lock.places() }
  func nights() -> [NightRecord] { lock.nights() }
  func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    lock(at: now).would(command, at: now)
  }
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    await lock(at: now).send(command, at: now)
  }

  func status(at now: Date) -> LockStatus {
    let status = lock(at: now).status(at: now)
    return kept.withLock { kept in
      switch fault {
      case .staysLocked:
        if status.isLocked {
          kept.seen = status
        } else if let seen = kept.seen, let end = seen.span?.unlock, now > end {
          return seen
        }
      case .forgetsToRelock where kept.restarted:
        if case .unlocked = status.state {
          kept.seen = status
        } else if status.isLocked, kept.seen?.span == status.span {
          return LockStatus(.open, span: status.span, apps: 6, unlocksLeft: 3, version: 0)
        }
      case .locksTooLong:
        if status.isLocked, let span = status.span {
          let long = Span(lock: span.lock, unlock: span.lock.addingTimeInterval(15 * 3600))
          return LockStatus(status.state, span: long, apps: 6, unlocksLeft: 3, version: 0)
        }
      // Ten minutes in, the lock lets go, or takes another hour.
      case .endsEarly:
        if status.isLocked, let span = status.span, now > span.lock.addingTimeInterval(600) {
          return LockStatus(.open, span: span, apps: 6, unlocksLeft: 3, version: 0)
        }
      case .endsLater:
        if status.isLocked, let span = status.span, now > span.lock.addingTimeInterval(600) {
          let later = Span(lock: span.lock, unlock: span.unlock.addingTimeInterval(3600))
          return LockStatus(status.state, span: later, apps: 6, unlocksLeft: 3, version: 0)
        }
      default: break
      }
      return status
    }
  }

  func happened(_ event: PhoneEvent, at now: Date) {
    kept.withLock { kept in
      switch event {
      case .moved(let zone):
        let running = kept.old.flatMap { now < $0.until ? $0 : nil }
        let status = (running?.lock ?? kept.lock).status(at: now)
        if running == nil, status.isNight, let end = status.span?.unlock {
          kept.old = (kept.lock, end)
        }
        kept.person.timeZone = zone
        kept.lock = StandInLock(kept.person)
        kept.seen = nil
      case .access(let on):
        kept.lock.pretend(on ? nil : .broken(.accessOff))
        kept.old?.lock.pretend(on ? nil : .broken(.accessOff))
      case .restarted: kept.restarted = true
      default: break
      }
    }
  }
}

/// Says as little as a real part might: a line about the lock, one question in a morning, and a
/// reminder 10 minutes before the lock.
final class RemindingMessages: MessagePart {
  private struct Kept {
    var answered = false
    var reminder: Date?
  }
  private let kept = Mutex(Kept())
  private let outbox: RecordingOutbox
  private let fault: Fault?

  init(_ outbox: RecordingOutbox, fault: Fault?) {
    self.outbox = outbox
    self.fault = fault
  }

  private func say(
    _ id: String, _ rank: Message.Rank, _ now: Date, _ topics: Set<Message.Topic> = []
  ) -> ApprovedMessage {
    ApprovedMessage(
      Message(
        id: id, rank: rank, title: Phrase(id), shows: DateInterval(start: now, duration: 600),
        topics: topics))
  }

  func message(for snapshot: Snapshot) -> ApprovedMessage? {
    if snapshot.lock.isNight { return say("locked", .locked, snapshot.now, [.lockTime]) }
    let topics: Set<Message.Topic> = fault == .talksSleep ? [.sleepTimes] : [.lockTime]
    return say("lock-time", .lockTime, snapshot.now, topics)
  }

  func question(for snapshot: Snapshot) -> ApprovedMessage? {
    let hour = snapshot.calendar.component(.hour, from: snapshot.now)
    if fault == .asksAtNight, snapshot.lock.isNight {
      return say("still-up", .question, snapshot.now)
    }
    guard !snapshot.lock.isNight, (8..<20).contains(hour) else { return nil }
    let id = fault == .asksTwice && hour >= 15 ? "wakes-you" : "coffee"
    return say(id, .question, snapshot.now)
  }

  func answered(_ id: Message.ID, _ answer: Answer, at now: Date) async {}

  func plan(_ status: LockStatus, at now: Date, moved: Bool) async {
    let last = kept.withLock { $0.reminder }
    let recent = last.map { $0 <= now && now.timeIntervalSince($0) < 18 * 3600 } ?? false
    guard status.state == .open, let lock = status.span?.lock, lock > now.addingTimeInterval(600),
      !recent
    else {
      await outbox.cancel("lock-in-10")
      return
    }
    if moved { await outbox.cancel("lock-in-10") }
    let when = lock.addingTimeInterval(-600)
    kept.withLock { $0.reminder = when }
    let message = say("lock-in-10", .lockTime, now)
    _ = await outbox.send(message, at: when, sound: true)
    if fault == .remindsTwice {
      _ = await outbox.send(
        say("lock-soon", .lockTime, now), at: when.addingTimeInterval(60), sound: false)
    }
    if fault == .ringsAtNight {
      _ = await outbox.send(
        say("psst", .lockTime, now), at: lock.addingTimeInterval(60), sound: true)
    }
    if fault == .friendsFlood {
      for n in 0..<4 {
        _ = await outbox.send(say("friend-\(n)", .night, now, [.friends]), at: when, sound: false)
      }
    }
  }
}

struct StandInRig: Rig {
  let timed: MovingLock
  let words: RemindingMessages
  let plan: any PlanPart
  var lock: any LockPart { timed }
  var messages: (any MessagePart)? { words }

  init(_ person: Person, _ outbox: RecordingOutbox, fault: Fault? = nil) {
    timed = MovingLock(person, fault: fault)
    words = RemindingMessages(outbox, fault: fault)
    plan = StandInPlan(person)
  }

  func happened(_ event: PhoneEvent, at now: Date, calendar: Calendar) async {
    timed.happened(event, at: now)
    var moved = false
    if case .moved = event { moved = true }
    await words.plan(timed.status(at: now), at: now, moved: moved)
  }
}
