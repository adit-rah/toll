import Foundation
import Promises

// Every part as the screens get it. A command after the door is shut is refused, and so is whatever
// would write. "It's urgent" and reaching for help always get through: they only ever open apps.

extension LockCommand {
  var isWayOut: Bool { self == .unlock(.urgent) || self == .unlockForHelp }
}

final class DooredLock: LockPart {
  let lock: any LockPart
  let door: Door
  let phone: any StartingPhone

  init(_ lock: any LockPart, _ door: Door, _ phone: any StartingPhone) {
    self.lock = lock
    self.door = door
    self.phone = phone
  }

  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    guard door.enter() else {
      guard command.isWayOut else {
        return .refused(.notSetUp, lock.status(at: now))
      }
      // A deletion is at work: nothing of the lock's is written, and nothing locks again.
      await phone.openEverything()
      return .done(lock.status(at: now))
    }
    defer { door.leave() }
    return await lock.send(command, at: now)
  }

  /// Told of a command that was answered and that the lock then wouldn't do.
  func whenRefused(
    _ hear: @escaping @Sendable (LockCommand, LockAnswer.Refusal, LockStatus) -> Void
  ) { (lock as? LockAhead)?.whenRefused(hear) }

  func whenChanged(_ hears: @escaping @Sendable () -> Void) {
    (lock as? LockAhead)?.lock.whenChanged(hears)
  }

  func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    guard door.isShut else { return lock.would(command, at: now) }
    let status = lock.status(at: now)
    return command.isWayOut ? .done(status) : .refused(.notSetUp, status)
  }
  func status(at now: Date) -> LockStatus { OneLook.status(of: lock, at: now) }
  func look(at now: Date) async {
    guard door.enter() else { return }
    defer { door.leave() }
    await lock.look(at: now)
  }
  /// Telling the lock writes its file, so it waits for a deletion like any look.
  func seen(_ places: [UUID: Bool], at now: Date) async {
    guard door.enter() else { return }
    defer { door.leave() }
    await lock.seen(places, at: now)
  }
  func nights() -> [NightRecord] { OneLook.notes(of: lock)?.nights ?? lock.nights() }
  func usual() -> UsualHours? {
    guard let notes = OneLook.notes(of: lock) else { return lock.usual() }
    return notes.usual
  }
  func rules() -> NightRules { OneLook.notes(of: lock)?.rules ?? lock.rules() }
  func daytime() -> [DaytimeLock] { OneLook.notes(of: lock)?.daytime ?? lock.daytime() }
  func places() -> [SavedPlace] { OneLook.notes(of: lock)?.places ?? lock.places() }
  func notes() -> LockNotes { lock.notes() }
}

/// The lock while a deletion hasn't managed to open apps: a way out of them, and nothing else.
final class WayOut: LockPart {
  let lock: any LockPart
  let phone: any StartingPhone

  init(_ lock: any LockPart, _ phone: any StartingPhone) {
    self.lock = lock
    self.phone = phone
  }

  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    guard command.isWayOut else {
      return .refused(.notSetUp, lock.status(at: now))
    }
    await phone.openEverything()
    return .done(lock.status(at: now))
  }

  func would(_ command: LockCommand, at now: Date) -> LockAnswer {
    let status = lock.status(at: now)
    return command.isWayOut ? .done(status) : .refused(.notSetUp, status)
  }
  func status(at now: Date) -> LockStatus { lock.status(at: now) }
  func nights() -> [NightRecord] { lock.nights() }
  func usual() -> UsualHours? { lock.usual() }
  func rules() -> NightRules { lock.rules() }
  func daytime() -> [DaytimeLock] { lock.daytime() }
  func places() -> [SavedPlace] { lock.places() }
}

/// The plan saves what it works out, so asking it counts too.
final class DooredPlan: PlanPart {
  let plan: any PlanPart
  let door: Door

  init(_ plan: any PlanPart, _ door: Door) {
    self.plan = plan
    self.door = door
  }

  private func inside<T>(_ shut: T, _ work: (any PlanPart) -> T) -> T {
    guard door.enter() else { return shut }
    defer { door.leave() }
    return work(plan)
  }

  func canRead() -> Bool { inside(false) { $0.canRead() } }
  func plan(at now: Date) -> Plan? { inside(nil) { $0.plan(at: now) } }
  func tonight(_ night: Night) -> Tonight? { inside(nil) { $0.tonight(night) } }
  func offer(at now: Date) -> PlanOffer? { inside(nil) { $0.offer(at: now) } }
  func holdingStill(at now: Date) -> HoldingStill? { inside(nil) { $0.holdingStill(at: now) } }
  func situation(at now: Date) -> Situation { inside(.notKnown) { $0.situation(at: now) } }
  func justTheLockChoice() -> Bool? { inside(nil) { $0.justTheLockChoice() } }
  func history() -> [PlanEvent] { inside([]) { $0.history() } }
  func questions(at now: Date) -> [PlanQuestion] { inside([]) { $0.questions(at: now) } }
  func facts(at now: Date) -> Facts { inside(Facts()) { $0.facts(at: now) } }
  func healthAnswer() -> HealthAnswer { inside(.careful) { $0.healthAnswer() } }
  func words(for offer: PlanOffer, name: String, at now: Date) -> OfferWords {
    let none = OfferWords(title: Phrase(""), detail: nil, accept: Phrase(""), keep: Phrase(""))
    return inside(none) { $0.words(for: offer, name: name, at: now) }
  }
  func opensCurtains() -> Bool { inside(true) { $0.opensCurtains() } }
  func read(nights: [SleepDay], at now: Date) { inside(()) { $0.read(nights: nights, at: now) } }
  func nightsRead() -> [SleepDay] { inside([]) { $0.nightsRead() } }
  func calendarTimes(lastEnd: Date?, firstStart: Date?, at now: Date) {
    inside(()) { $0.calendarTimes(lastEnd: lastEnd, firstStart: firstStart, at: now) }
  }

  func send(_ command: PlanCommand, at now: Date) async -> PlanAnswer {
    guard door.enter() else { return .expired }
    defer { door.leave() }
    return await plan.send(command, at: now)
  }

  func lockRefused(_ command: LockCommand, at now: Date) {
    inside(()) { $0.lockRefused(command, at: now) }
  }

  func settle(at now: Date) async {
    guard door.enter() else { return }
    defer { door.leave() }
    await plan.settle(at: now)
  }
}

final class DooredMessages: MessagePart {
  let messages: any MessagePart
  let door: Door

  init(_ messages: any MessagePart, _ door: Door) {
    self.messages = messages
    self.door = door
  }

  func switchedOff() -> Set<String> {
    guard door.enter() else { return [] }
    defer { door.leave() }
    return messages.switchedOff()
  }

  func began(on night: Night) {
    guard door.enter() else { return }
    defer { door.leave() }
    messages.began(on: night)
  }

  func message(for snapshot: Snapshot) -> ApprovedMessage? {
    guard door.enter() else { return nil }
    defer { door.leave() }
    return messages.message(for: snapshot)
  }

  func question(for snapshot: Snapshot) -> ApprovedMessage? {
    guard door.enter() else { return nil }
    defer { door.leave() }
    return messages.question(for: snapshot)
  }

  func card(for snapshot: Snapshot) -> ApprovedMessage? {
    guard door.enter() else { return nil }
    defer { door.leave() }
    return messages.card(for: snapshot)
  }

  func shown(_ id: Message.ID, at now: Date) {
    guard door.enter() else { return }
    defer { door.leave() }
    messages.shown(id, at: now)
  }

  func answered(_ id: Message.ID, _ answer: MessageAnswer, at now: Date) async {
    guard door.enter() else { return }
    defer { door.leave() }
    await messages.answered(id, answer, at: now)
  }

  func heard(_ command: AppCommand, at now: Date) async {
    guard door.enter() else { return }
    defer { door.leave() }
    await messages.heard(command, at: now)
  }
}

final class DooredOutbox: Outbox {
  let outbox: any Outbox
  let door: Door

  init(_ outbox: any Outbox, _ door: Door) {
    self.outbox = outbox
    self.door = door
  }

  func send(_ message: ApprovedMessage, at when: Date, sound: Bool) async -> Sent {
    guard door.enter() else { return .notAllowed }
    defer { door.leave() }
    return await outbox.send(message, at: when, sound: sound)
  }

  func cancel(_ id: Message.ID) async {
    guard door.enter() else { return }
    defer { door.leave() }
    await outbox.cancel(id)
  }

  func replan(_ snapshot: Snapshot, appIsOpen: Bool) async {
    guard door.enter() else { return }
    defer { door.leave() }
    await outbox.replan(snapshot, appIsOpen: appIsOpen)
  }
}
