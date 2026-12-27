import Foundation
import FriendsPages
import Promises
import StandIns
import Testing

@testable import Messages

/// "Go to bed" from a friend says the same in a notification as on its page, whatever the lock, the
/// hour and the answers are.
struct GoToBedTests {
  private let friend = StandInFriends.some(1)[0]

  @Test func theNoteOffersALockExactlyWhereThePageDoes() throws {
    var offered = 0
    var held = 0
    for now in everyone() {
      let mayLock = FriendPages.mayLockNow(forAFriend: now)
      let page = FriendPages.page(.goToBed, FriendPages.start(.goToBed, now), now)
      #expect((page.main?.id == "lock") == mayLock, "\(now.lock) \(now.now)")

      let answer = now.facts.value(.healthAnswer, at: now.now) ?? .notAsked
      let messenger = Messenger(
        appName: "Appname", health: { answer }, calendar: { [calendar = now.calendar] in calendar })
      guard let note = messenger.note(for: .goToBed(friend, mayLock: mayLock), now) else {
        continue
      }
      let locks = note.message.buttons.contains { $0.command == lockNow }
      #expect(locks == mayLock, "\(now.lock) \(now.now) \(now.situation) \(answer)")
      if locks { offered += 1 } else { held += 1 }

      // And a tap does the same in both places.
      var state = FriendPages.start(.goToBed, now)
      let steps = FriendPages.tap(.tap("lock"), on: .goToBed, &state, now)
      #expect(steps.contains(.send(lockNow)) == mayLock)
    }
    // Neither side of it went untried.
    #expect(offered > 0)
    #expect(held > 0)
  }

  private var lockNow: AppCommand { .lock(.lockNow(from: .friend)) }

  /// Every lock state, hour, number of apps, situation and answer about health, with each other.
  private func everyone() -> [Snapshot] {
    let calendar = People.losesTrack.calendar
    let night = Night(year: 2026, month: 12, day: 23)
    let hours = UsualHours(every: .init(lock: TimeOfDay(23), unlock: TimeOfDay(7)))
    guard let span = night.span(lock: TimeOfDay(23), unlock: TimeOfDay(7), in: calendar) else {
      return []
    }
    var all: [Snapshot] = []
    for before in [11.0, 8, 6, 5.9, 2, 0.1, -0.1, -3] {
      let now = span.lock.addingTimeInterval(-before * 3600)
      let states: [LockState] = [
        .open, .away, .skipped, .due, .notSetUp(.apps), .broken(.accessOff),
        .paused(.chosen, until: nil), .locked(.init(since: now)), .overdue(since: now),
        .waiting(opens: now.addingTimeInterval(300)),
        .unlocked(.fiveMinutes, locksAgain: now.addingTimeInterval(300)),
      ]
      for state in states {
        for (apps, span) in [(6, span), (0, span), (6, nil)] as [(Int, Span?)] {
          for situation in [[], .healthCaution, .troubleSleeping, .ill, .newBaby] as [Situation] {
            for answer in [HealthAnswer.clear, .careful, .notAsked] {
              var facts = Facts()
              facts[.healthAnswer] = Fact(answer, source: .told, asOf: now)
              all.append(
                Snapshot(
                  now: now, calendar: calendar,
                  lock: LockStatus(state, span: span, apps: apps, unlocksLeft: 3, version: 1),
                  usual: hours, situation: situation, facts: facts, sky: .toronto,
                  friends: [friend],
                  friendsNow: FriendsNow(place: .here, friends: [friend], goToBed: [friend.id])))
            }
          }
        }
      }
    }
    return all
  }
}
