import Foundation
import Promises

// Every part as the screens get it. A command after the door is shut is refused, and so is whatever
// would write.

final class DooredLock: LockPart {
  let lock: any LockPart
  let door: Door

  init(_ lock: any LockPart, _ door: Door) {
    self.lock = lock
    self.door = door
  }

  func send(_ command: LockCommand, at now: Date) async -> LockAnswer {
    guard door.enter() else { return .refused(.notSetUp, lock.status(at: now)) }
    defer { door.leave() }
    return await lock.send(command, at: now)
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

  func plan(at now: Date) -> Plan? { inside(nil) { $0.plan(at: now) } }
  func tonight(_ night: Night) -> Tonight? { inside(nil) { $0.tonight(night) } }
  func offer(at now: Date) -> PlanOffer? { inside(nil) { $0.offer(at: now) } }
  func holdingStill(at now: Date) -> HoldingStill? { inside(nil) { $0.holdingStill(at: now) } }
  func situation(at now: Date) -> Situation { inside([]) { $0.situation(at: now) } }
  func history() -> [PlanEvent] { inside([]) { $0.history() } }
  func questions(at now: Date) -> [PlanQuestion] { inside([]) { $0.questions(at: now) } }
  func facts(at now: Date) -> Facts { inside(Facts()) { $0.facts(at: now) } }
  func healthAnswer() -> HealthAnswer { inside(.careful) { $0.healthAnswer() } }
  func words(for offer: PlanOffer, name: String, at now: Date) -> OfferWords {
    plan.words(for: offer, name: name, at: now)
  }
  func opensCurtains() -> Bool { plan.opensCurtains() }
  func read(nights: [SleepDay], at now: Date) { inside(()) { $0.read(nights: nights, at: now) } }
  func calendarTimes(lastEnd: Date?, firstStart: Date?, at now: Date) {
    inside(()) { $0.calendarTimes(lastEnd: lastEnd, firstStart: firstStart, at: now) }
  }

  func send(_ command: PlanCommand, at now: Date) async -> PlanAnswer {
    guard door.enter() else { return .expired }
    defer { door.leave() }
    return await plan.send(command, at: now)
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

  func answered(_ id: Message.ID, _ answer: MessageAnswer, at now: Date) async {
    guard door.enter() else { return }
    defer { door.leave() }
    await messages.answered(id, answer, at: now)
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
}
