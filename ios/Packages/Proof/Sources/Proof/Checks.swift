import Foundation
import Promises

/// The lock rules, held across one life: it has to remember what was locked to know when something
/// came open, or stayed shut, that nobody asked for.
struct LockWatch {
  /// A lock seen on, until the time it said.
  private struct Held {
    var span: Span
    var undoUntil: Date?
    var unlocked = false
  }
  private var held: Held?

  /// iPhone took access away, which lifts the lock whatever it said.
  mutating func released() { held = nil }

  /// The only commands that may end a lock. Whatever the lock answers to the rest, it isn't let go.
  mutating func asked(_ command: LockCommand, _ answer: LockAnswer, at now: Date) {
    if case .refused = answer { return }
    switch command {
    case .imUp, .deleteEverything: held = nil
    case .undo(let from):
      let late: TimeInterval = from == .widget ? 290 : 0
      if let until = held?.undoUntil, now <= until + late { held = nil }
    default: break
    }
  }

  mutating func see(_ status: LockStatus, at now: Date, who: String, _ faults: inout Faults) {
    if let held, now >= held.span.unlock { self.held = nil }
    // With a daytime lock on, the hours said are of everything that's on, and they move as daytime
    // locks do. A watch that knows the daytime locks has to judge those.
    guard status.daytime.isEmpty else {
      held = nil
      return
    }
    if status.isLocked {
      if let span = status.span, span.contains(now) {
        keeps(span.unlock, at: now, who: who, &faults)
        var undoUntil: Date?
        if case .locked(let locked) = status.state { undoUntil = locked.undoUntil }
        held = Held(span: span, undoUntil: undoUntil)
        if span.minutes > Numbers.longestLockMinutes {
          faults.add(.lockTooLong, who, now, "\(span.minutes) minutes")
        }
      } else {
        faults.add(
          .lockedPastUnlock, who, now, "\(status.state), span \(String(describing: status.span))")
      }
      return
    }
    switch status.state {
    case .unlocked(_, let again):
      if again <= now || again.timeIntervalSince(now) > 3600 {
        faults.add(.unlockedForGood, who, now, "unlocked, locks again \(again.ISO8601Format())")
      }
      if let span = status.span { keeps(span.unlock, at: now, who: who, &faults) }
      held?.unlocked = true
    case .overdue(let since) where now.timeIntervalSince(since) > Numbers.unlockMayTake:
      faults.add(.lockedPastUnlock, who, now, "still not unlocked since \(since.ISO8601Format())")
    default:
      if let held {
        let rule: Rule = held.unlocked && status.state == .open ? .unlockedForGood : .endedEarly
        faults.add(
          rule, who, now,
          "\(status.state), though locked until \(held.span.unlock.ISO8601Format())")
      }
      held = nil
    }
  }

  private func keeps(_ unlock: Date, at now: Date, who: String, _ faults: inout Faults) {
    guard let said = held?.span.unlock, unlock != said else { return }
    faults.add(
      unlock < said ? .endedEarly : .endsLater, who, now,
      "now until \(unlock.ISO8601Format()), said \(said.ISO8601Format())")
  }
}

/// What may not be said once the night has begun. What's left is about the lock.
private let dayRanks: Set<Message.Rank> = [.morning, .question, .freeTime, .plan, .lastHour]
private let newTopics: Set<Message.Topic> = [
  .question, .suggestion, .planChange, .test, .earlierLock, .comparison,
]
private let sleepTopics: Set<Message.Topic> = [.sleepTimes, .sleepLength]

/// The rules about what is shown.
struct MessageWatch {
  private var asked: [DateComponents: Message.ID] = [:]

  mutating func see(
    shown: Message?, question: Message?, night: Bool, situation: Situation,
    at now: Date, calendar: Calendar, who: String, _ faults: inout Faults
  ) {
    if let question {
      let date = calendar.dateComponents([.year, .month, .day], from: now)
      if let first = asked[date], first != question.id {
        faults.add(.twoQuestions, who, now, "\(first), then \(question.id)")
      }
      asked[date] = question.id
      if night { faults.add(.newAfterLock, who, now, "asks \(question.id)") }
    }
    if night, let shown,
      dayRanks.contains(shown.rank) || !shown.topics.isDisjoint(with: newTopics)
    {
      faults.add(.newAfterLock, who, now, "shows \(shown.id)")
    }
    for message in [shown, question].compactMap({ $0 }) {
      checkSleep(message, situation, at: now, who: who, &faults)
      if healthForbids(message, situation) {
        faults.add(.healthOffer, who, now, "\(message.id) offers it")
      }
      for words in soldWords(message) {
        faults.add(.soldSaysLock, who, now, "\(message.id): \"\(words)\"")
      }
    }
  }
}

func checkSleep(
  _ message: Message, _ situation: Situation, at now: Date, who: String, _ faults: inout Faults
) {
  if situation.contains(.troubleSleeping), !message.topics.isDisjoint(with: sleepTopics) {
    faults.add(.sleepTimeWhenOff, who, now, "\(message.id) is about sleep")
  }
}

/// The rules about what is sent. Each reminder is judged when it comes due, by what the lock was doing
/// at that moment, so a lock moved later doesn't make an earlier one look late.
struct SentWatch {
  private var judged: Set<String> = []
  private var byDay: [DateComponents: Int] = [:]
  private var byNight: [Date: Int] = [:]
  private var fromFriends: [Night: Int] = [:]

  mutating func see(
    _ sent: [RecordingOutbox.Delivery], upTo now: Date, lock: (Date) -> LockStatus?,
    situation: Situation, calendar: Calendar, who: String, _ faults: inout Faults
  ) {
    for delivery in sent.sorted(by: { $0.when < $1.when }) where delivery.when <= now {
      let message = delivery.message
      let when = delivery.when
      guard judged.insert("\(message.id) \(when.timeIntervalSince1970)").inserted else { continue }
      let status = lock(when)
      let inside = status?.isNight == true
      checkSleep(message, situation, at: when, who: who, &faults)
      if inside, delivery.sound {
        faults.add(.soundAfterLock, who, when, "\(message.id) makes a sound")
      }
      if message.topics.contains(.friends) {
        let night = Night(containing: when, in: calendar)
        fromFriends[night, default: 0] += 1
        if fromFriends[night, default: 0] > Numbers.fromFriendsAnEvening {
          faults.add(.tooManyFromFriends, who, when, "\(message.id) is one too many")
        }
        continue
      }
      // A lock that can't work is said whatever else has been.
      if message.topics.contains(.lockFault) { continue }
      if inside { faults.add(.newAfterLock, who, when, "sends \(message.id)") }
      let soon =
        status?.span.map {
          $0.lock.addingTimeInterval(-Numbers.nightBeginsBeforeLock) <= when && when < $0.unlock
        } ?? false
      if inside || soon, let unlock = status?.span?.unlock {
        byNight[unlock, default: 0] += 1
        if byNight[unlock, default: 0] > Numbers.fromTheAppByNight {
          faults.add(.tooManyFromTheApp, who, when, "\(message.id) is the night's second")
        }
      } else {
        let date = calendar.dateComponents([.year, .month, .day], from: when)
        byDay[date, default: 0] += 1
        if byDay[date, default: 0] > Numbers.fromTheAppByDay {
          faults.add(.tooManyFromTheApp, who, when, "\(message.id) is the day's second")
        }
      }
    }
  }
}
