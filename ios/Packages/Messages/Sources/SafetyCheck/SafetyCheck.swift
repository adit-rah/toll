import Foundation
@_spi(SafetyCheck) import Promises

/// Removes a message, or swaps in a fixed one, for one person's situation. It judges by what a
/// message is about and never by its words, so a message with no topic is removed: nothing gets
/// through by saying nothing about itself.
public struct SafetyCheck: SafetyChecking {
  /// Drawn on the plan after a bad night. Not to be reworded.
  public static let drivingWarning = Phrase("If you feel sleepy, don’t drive.")

  public init() {}

  public func check(_ message: Message, for situation: Situation, at now: Date)
    -> ApprovedMessage?
  {
    guard !message.topics.isEmpty else { return nil }
    // A night under 5 hours: the warning first, for everyone, and the number after it only for
    // someone who may see sleep numbers.
    if situation.contains(.veryShortNight), !message.topics.isDisjoint(with: [.sleepLength]) {
      return ApprovedMessage(warning(from: message, with: situation))
    }
    guard Self.allows(message.topics, situation) else { return nil }
    if situation.contains(.healthCaution), message.topics.contains(.getUp) {
      return ApprovedMessage(withoutDetail(message))
    }
    return ApprovedMessage(message)
  }

  static func allows(_ topics: Set<Message.Topic>, _ situation: Situation) -> Bool {
    if situation.contains(.justTheLock) {
      let lock: Set<Message.Topic> = [.lockTime, .lockFault]
      // The driving warning is for everyone.
      let ofTheLock = !topics.isDisjoint(with: lock) && topics.isSubset(of: lock.union([.reminder]))
      if !ofTheLock, topics != [.driving] { return false }
    }
    return topics.isDisjoint(with: removed(for: situation))
  }

  /// What a situation takes away. "Just the lock" also keeps nothing but the lock.
  public static func removed(for situation: Situation) -> Set<Message.Topic> {
    var removed: Set<Message.Topic> = []
    let sleep: Set<Message.Topic> = [.sleepTimes, .sleepLength]
    if situation.contains(.troubleSleeping) {
      removed.formUnion(sleep.union([.nap, .comparison, .earlierLock]))
    }
    if situation.contains(.newBaby) {
      removed.formUnion(sleep.union([.suggestion, .question, .reminder, .test]))
    }
    if situation.contains(.hardTime) { removed.formUnion([.suggestion, .question, .reminder]) }
    if situation.contains(.healthCaution) {
      removed.formUnion([.test, .planChange, .earlierLock, .nap])
    }
    let holding: [Situation] = [.ill, .away, .shifts, .somethingBig, .ramadan, .hardTime, .newBaby]
    if holding.contains(where: situation.contains) {
      removed.formUnion([.suggestion, .test, .planChange, .earlierLock])
    }
    return removed
  }

  /// "Can't sleep?" stays, without what it says to do.
  private func withoutDetail(_ message: Message) -> Message {
    Message(
      id: message.id, rank: message.rank, title: message.title, buttons: message.buttons,
      shows: message.shows, topics: message.topics.subtracting([.getUp]), opens: message.opens,
      from: message.from)
  }

  private func warning(from message: Message, with situation: Situation) -> Message {
    let numberToo = Self.allows([.sleepLength], situation)
    return Message(
      id: message.id, rank: message.rank, title: Self.drivingWarning,
      detail: numberToo ? message.title : nil,
      buttons: message.buttons.filter { $0.command == .lock(.unlock(.urgent)) },
      shows: message.shows, topics: [.driving])
  }
}
