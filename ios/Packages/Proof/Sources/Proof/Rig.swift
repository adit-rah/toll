import Foundation
import Promises
import Synchronization

/// The parts of one made-up phone. Whoever builds a part writes one of these around it, and the runner
/// steps it through the same lives as everyone else's.
public protocol Rig: Sendable {
  var lock: any LockPart { get }
  var plan: any PlanPart { get }
  /// Nil until there's a part to say things.
  var messages: (any MessagePart)? { get }
  /// The phone did something. Real parts run their timers and hand reminders to the outbox here.
  func happened(_ event: PhoneEvent, at now: Date, calendar: Calendar) async
}

public enum PhoneEvent: Sendable, Equatable {
  /// A timer fired, or iPhone woke a part for any other reason.
  case woke
  case opened
  case restarted
  /// The phone changed its time zone.
  case moved(String)
  case access(Bool)
}

/// Stands where iPhone's reminders would, and remembers what would have reached the person.
public final class RecordingOutbox: Outbox {
  public struct Delivery: Sendable, Equatable {
    public let message: Message
    public let when: Date
    public let sound: Bool
  }

  private struct Kept {
    var now = Date.distantPast
    var allowed = true
    var deliveries: [Delivery] = []
  }
  private let kept = Mutex(Kept())

  public init() {}

  func set(now: Date) { kept.withLock { $0.now = now } }
  func set(allowed: Bool) { kept.withLock { $0.allowed = allowed } }
  public var deliveries: [Delivery] { kept.withLock { $0.deliveries } }

  public func send(_ approved: ApprovedMessage, at when: Date, sound: Bool) async -> Sent {
    kept.withLock { kept in
      guard kept.allowed else { return .notAllowed }
      // As on iPhone, the same id still waiting is replaced, not added.
      kept.deliveries.removeAll { $0.message.id == approved.message.id && $0.when > kept.now }
      kept.deliveries.append(Delivery(message: approved.message, when: when, sound: sound))
      return .planned
    }
  }

  public func cancel(_ id: Message.ID) async {
    kept.withLock { kept in
      kept.deliveries.removeAll { $0.message.id == id && $0.when > kept.now }
    }
  }
}
