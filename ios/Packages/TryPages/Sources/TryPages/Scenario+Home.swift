import Foundation
import Promises

extension Scenario {
  /// What only home, or the lock just after an agreed time, has to show.
  public enum HomeState: String, CaseIterable, Sendable {
    /// The Monday of a week the calendar shows as full.
    case fullWeek = "full-week"
    /// They've been outside this morning.
    case outside = "been-outside"
    /// Apps locked at the time they and a friend both said yes to.
    case together
    /// This week's review is waiting on Tonight.
    case review = "review-ready"
    /// The evening after their first, when the widget is offered.
    case secondEvening = "second-evening"

    func stand(_ now: inout Snapshot) {
      switch self {
      case .fullWeek:
        now.facts[.fullWeek] = Fact(
          now.night.adding(7, in: now.calendar), source: .told, asOf: now.now)
        now.facts[.fullWeekDays] = Fact(4, source: .told, asOf: now.now)
      case .outside:
        now.facts[FactKey<Bool>("outside.today")] = Fact(true, source: .told, asOf: now.now)
      case .review:
        let waiting = Message(
          id: "weekly-review", rank: .question,
          title: Phrase("Your weekly review is ready"),
          shows: DateInterval(start: now.now.addingTimeInterval(-3600), duration: 7200),
          opens: PageID("sunday"))
        now.facts[FactKey<Message>("home.question")] = Fact(waiting, source: .told, asOf: now.now)
      case .secondEvening:
        let done = SetUp(finished: true, firstEvening: now.night.adding(-1, in: now.calendar))
        now.own[OwnKey<SetUp>("setup")] = done
      case .together:
        guard let friend = now.friends.first, let lock = now.lock.span?.lock else { return }
        now.friendsNow.turnIns = [.init(friend: friend.id, at: lock, stage: .agreed)]
      }
    }

    /// The two of setup's answers this needs, under setup's own names.
    private struct SetUp: Codable, Equatable {
      let finished: Bool
      let firstEvening: Night
    }
  }
}
