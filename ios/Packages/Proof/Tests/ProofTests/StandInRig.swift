import Foundation
import Proof
@_spi(SafetyCheck) import Promises
import StandIns
import Synchronization

/// What a test can break, one at a time.
enum Fault: Sendable, Equatable {
  case staysLocked, forgetsToRelock, asksTwice, remindsTwice, friendsFlood, ringsAtNight
  case asksAtNight, talksSleep
}

/// The stand-in lock never lets a state end. This adds the timers a real phone would have.
final class TimedLock: LockPart {
  private struct Kept {
    var lock: StandInLock
    var person: Person
    var ends: Date?
    var accessOff = false
  }
  private let kept: Mutex<Kept>
  private let fault: Fault?

  init(_ person: Person, fault: Fault? = nil) {
    kept = Mutex(Kept(lock: StandInLock(person), person: person))
    self.fault = fault
  }

  private var lock: StandInLock { kept.withLock { $0.lock } }
  func status(at now: Date) -> LockStatus { lock.status(at: now) }
  func nights() -> [NightRecord] { lock.nights() }
  func usual() -> UsualHours? { lock.usual() }
  func rules() -> NightRules { lock.rules() }
  func daytime() -> [DaytimeLock] { lock.daytime() }

  /// Where the stand-in takes something a lock must not, the command stops here.
  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    let lock = self.lock
    let before = lock.status(at: now)
    switch command {
    case .setUsual where before.isNight, .setRules where before.isNight:
      return .fromMorning(before)
    case .lockLater where before.isNight, .turnIn where before.isNight:
      return .refused(.alreadyLocked, before)
    case .lockNow where (before.span?.unlock ?? now) <= now:
      return .refused(.tooLate, before)
    case .keepLocked, .lockAgain, .resume:
      // Sending these to the stand-in would drop an early lock with them.
      lock.pretend(nil)
    case .lockLater, .turnIn, .tonight:
      lock.pretend(nil)
      _ = await lock.send(command, at: now)
    default:
      _ = await lock.send(command, at: now)
    }
    kept.withLock { kept in
      let status = lock.status(at: now)
      kept.ends =
        switch status.state {
        case .locked: status.span?.unlock
        case .unlocked(_, let again): again
        case .waiting(let opens): opens
        case .paused(_, let until): until
        case .skipped:
          Night(containing: now, in: kept.person.calendar)
            .adding(1, in: kept.person.calendar)
            .date(at: .init(12), in: kept.person.calendar)
        default: nil
        }
      if kept.accessOff { lock.pretend(.broken(.accessOff)) }
    }
    return .done(lock.status(at: now))
  }

  func happened(_ event: PhoneEvent, at now: Date) {
    kept.withLock { kept in
      switch event {
      case .moved(let zone):
        kept.person.timeZone = zone
        kept.lock = StandInLock(kept.person)
        kept.ends = nil
      case .access(let on):
        kept.accessOff = !on
        kept.lock.pretend(on ? nil : .broken(.accessOff))
      case .restarted where fault == .forgetsToRelock:
        if case .unlocked = kept.lock.status(at: now).state { kept.lock.pretend(.open) }
      default: break
      }
      if let ends = kept.ends, now >= ends, fault != .staysLocked {
        kept.ends = nil
        kept.lock.pretend(kept.accessOff ? .broken(.accessOff) : nil)
      }
    }
  }
}

/// Says as little as a real part might: a line about the lock, one question in a morning, and a
/// reminder 10 minutes before the lock.
final class StandInMessages: MessagePart {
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
  let timed: TimedLock
  let words: StandInMessages
  let plan: any PlanPart
  var lock: any LockPart { timed }
  var messages: (any MessagePart)? { words }

  init(_ person: Person, _ outbox: RecordingOutbox, fault: Fault? = nil) {
    timed = TimedLock(person, fault: fault)
    words = StandInMessages(outbox, fault: fault)
    plan = StandInPlan(person)
  }

  func happened(_ event: PhoneEvent, at now: Date, calendar: Calendar) async {
    timed.happened(event, at: now)
    var moved = false
    if case .moved = event { moved = true }
    await words.plan(timed.status(at: now), at: now, moved: moved)
  }
}
