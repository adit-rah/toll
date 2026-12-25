import Foundation
import Promises

/// The lock rules, held across one life: it has to remember what was locked to know when something
/// came open that nobody opened.
struct LockWatch {
  /// The hours of a night seen locked and not let go by the person.
  private var held: Span?
  /// The person, or the world, gave a reason for apps to be open.
  mutating func released() { held = nil }

  mutating func see(_ status: LockStatus, at now: Date, who: String, _ faults: inout Faults) {
    if status.isLocked {
      if let span = status.span, span.contains(now) {
        held = span
        if span.minutes > Numbers.longestLockMinutes {
          faults.add(.lockTooLong, who, now, "\(span.minutes) minutes")
        }
      } else {
        faults.add(
          .lockedPastUnlock, who, now, "\(status.state), span \(String(describing: status.span))")
      }
    }
    switch status.state {
    case .unlocked(_, let again):
      if again <= now || again.timeIntervalSince(now) > 3600 {
        faults.add(.unlockedForGood, who, now, "unlocked, locks again \(again.ISO8601Format())")
      }
    case .open:
      if let held, held.contains(now) {
        faults.add(
          .unlockedForGood, who, now,
          "open, though locked until \(held.unlock.ISO8601Format()) and nobody let it go")
      }
      held = nil
    case .skipped, .paused, .away, .broken, .notSetUp: held = nil
    case .overdue(let since):
      if now.timeIntervalSince(since) > Numbers.unlockMayTake {
        faults.add(.lockedPastUnlock, who, now, "still not unlocked since \(since.ISO8601Format())")
      }
    case .due, .locked, .waiting: break
    }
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
