import Foundation
@_spi(SafetyCheck) import Promises
import Synchronization

/// Says one thing: when apps lock, or until when they're locked. It keeps the answers it's given, and
/// after "Send fewer" it's quiet.
public final class StandInMessages: MessagePart {
  private let kept = Mutex<[MessageAnswer]>([])
  public init() {}
  public var answers: [MessageAnswer] { kept.withLock { $0 } }

  public func message(for snapshot: Snapshot) -> ApprovedMessage? {
    guard let span = snapshot.lock.span, !answers.contains(.fewer) else { return nil }
    let locked = snapshot.lock.isLocked
    let time = locked ? span.unlock : span.lock
    let parts = snapshot.calendar.dateComponents([.hour, .minute], from: time)
    let hour = parts.hour ?? 0
    let minute = parts.minute ?? 0
    let clock =
      "\((hour + 11) % 12 + 1):\(minute < 10 ? "0" : "")\(minute) \(hour < 12 ? "am" : "pm")"
    let message = Message(
      id: "lock-time", rank: locked ? .locked : .lockTime,
      title: .init(locked ? "Apps locked until \(clock)" : "Apps lock at \(clock)"),
      buttons: locked ? [] : [.init(.init("Lock now"), .lock(.lockNow(from: .widget)))],
      shows: DateInterval(start: min(snapshot.now, time), end: time), topics: [.lockTime])
    return StandInSafety().check(message, for: snapshot.situation, at: snapshot.now)
  }
  public func question(for snapshot: Snapshot) -> ApprovedMessage? { nil }
  public func answered(_ id: Message.ID, _ answer: MessageAnswer, at now: Date) async {
    kept.withLock { $0.append(answer) }
  }
}

/// Approves everything, except that "Just the lock" hears about the lock and nothing else.
public struct StandInSafety: SafetyChecking {
  public init() {}
  public func check(_ message: Message, for situation: Situation, at now: Date) -> ApprovedMessage?
  {
    if situation.contains(.justTheLock), !message.topics.isSubset(of: [.lockTime, .lockFault]) {
      return nil
    }
    return ApprovedMessage(message)
  }
}

/// Keeps what it was given, so a test can look.
public final class StandInOutbox: Outbox {
  public struct Planned: Sendable, Equatable {
    public let message: ApprovedMessage
    public let when: Date
    public let sound: Bool
  }
  private let kept = Mutex<[Planned]>([])
  public init() {}
  public var planned: [Planned] { kept.withLock { $0 } }
  public func send(_ message: ApprovedMessage, at when: Date, sound: Bool) async -> Sent {
    kept.withLock { $0.append(.init(message: message, when: when, sound: sound)) }
    return .planned
  }
  public func cancel(_ id: Message.ID) async {
    kept.withLock { $0.removeAll { $0.message.message.id == id } }
  }
}

/// What this person's phone would know.
public struct StandInSenses: Sensing {
  public let person: Person
  public init(_ person: Person) { self.person = person }
  public func facts(at now: Date) async -> Facts { .standIn(person, at: now) }
}

/// Every window is on the phone. Three are free.
public struct StandInWindows: WindowLibrary {
  public var inUse: WindowID = .rooftops
  public init(inUse: WindowID = .rooftops) { self.inUse = inUse }
  public func state(_ id: WindowID) -> (Ownership, OnPhone) {
    ([.rooftops, .openSea, .plainSky].contains(id) ? .free : .notOwned, .builtIn)
  }
}
