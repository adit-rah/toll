import Foundation
@_spi(SafetyCheck) import Promises

/// Removes a message, or swaps in a fixed one, for one person's situation. It judges by what a
/// message is about and never by its words, so a message with no topic is removed: nothing gets
/// through by saying nothing about itself.
public struct SafetyCheck: SafetyChecking {
  /// Drawn on the plan after a bad night. Not to be reworded.
  public static let drivingWarning = Phrase("If you feel sleepy, don’t drive.")

  /// Later than this before they usually sleep, a nap takes sleep from the night. For the nap card and
  /// the nap page alike.
  public static let napBeforeSleepMinutes = 520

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
      return ApprovedMessage(withoutDetail(message, dropping: .getUp))
    }
    if situation.contains(.troubleSleeping), message.topics.contains(.goingBack) {
      return ApprovedMessage(withoutDetail(message, dropping: .goingBack))
    }
    return ApprovedMessage(message)
  }

  static func allows(_ topics: Set<Message.Topic>, _ situation: Situation) -> Bool {
    // The lock, and what they asked for themselves.
    let theirs: Set<Message.Topic> = [.lockTime, .lockFault, .theyAsked]
    let asksOrReminds: Set<Message.Topic> = [.question, .reminder]
    if situation.contains(.justTheLock) {
      // The driving warning is for everyone.
      // A friend's note is theirs too, when it says so. Nothing from us about Friends does.
      var besides = asksOrReminds
      if topics.contains(.theyAsked) { besides.formUnion([.friends, .windows]) }
      let ofTheirs = !topics.isDisjoint(with: theirs) && topics.isSubset(of: theirs.union(besides))
      if !ofTheirs, topics != [.driving] { return false }
    }
    // Shifts are "just the lock" for sleep, so no other reminder is left. Friends and windows
    // aren't about sleep, and stay.
    if situation.contains(.shifts), topics.contains(.reminder), topics.isDisjoint(with: theirs) {
      return false
    }
    var gone = removed(for: situation, tonightOnly: topics.contains(.tonightOnly))
    if topics.contains(.theyAsked) { gone.subtract(asksOrReminds) }
    return topics.isDisjoint(with: gone)
  }

  /// What a situation takes away. "Just the lock" also keeps nothing but the lock.
  public static func removed(for situation: Situation, tonightOnly: Bool = false)
    -> Set<Message.Topic>
  {
    var removed: Set<Message.Topic> = []
    let sleep: Set<Message.Topic> = [.sleepTimes, .sleepLength]
    let noSleepAdvice = sleep.union([.nap, .comparison, .earlierLock, .test])
    if situation.contains(.troubleSleeping) { removed.formUnion(noSleepAdvice) }
    if situation.contains(.shifts) {
      removed.formUnion(noSleepAdvice.union([.planChange, .suggestion, .question]))
    }
    if situation.contains(.newBaby) {
      removed.formUnion(sleep.union([.nap, .comparison, .suggestion, .question, .reminder, .test]))
    }
    if situation.contains(.hardTime) { removed.formUnion([.suggestion, .question, .reminder]) }
    if situation.contains(.healthCaution) {
      removed.formUnion([.test, .planChange, .earlierLock, .nap])
    }
    // While something in their life has changed, nothing new is suggested. An offer for tonight
    // alone changes nothing that lasts, though someone ill isn't offered an earlier one.
    let changed: [Situation] = [.ill, .away, .shifts, .somethingBig, .ramadan, .hardTime, .newBaby]
    if !tonightOnly, changed.contains(where: situation.contains) {
      removed.formUnion([.suggestion, .test, .planChange, .earlierLock, .nap])
    } else if situation.contains(.ill) {
      removed.insert(.earlierLock)
    }
    return removed
  }

  /// The first line stays: "Can't sleep?" without what to do, or "Go back" without their sleep time.
  private func withoutDetail(_ message: Message, dropping topic: Message.Topic) -> Message {
    Message(
      id: message.id, rank: message.rank, title: message.title, buttons: message.buttons,
      shows: message.shows, topics: message.topics.subtracting([topic]), opens: message.opens,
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
