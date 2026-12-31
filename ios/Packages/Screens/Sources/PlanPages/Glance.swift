import Foundation
import Pages
import Promises
import Words

/// What other pages show of the plan: what has changed in it, and what's being tried this week.
public enum PlanGlance {
  /// How long a change counts as this week's.
  private static let days = 7

  /// The first night isn't a change, and neither is keeping things as they were.
  public static func changes(_ now: Snapshot) -> [PlanEvent] {
    now.planHistory.filter {
      switch $0.what {
      case .started, .kept: false
      default: true
      }
    }
  }

  /// "3 changes since November" opens the list of them. Nil while there are none.
  public static func soFar(_ now: Snapshot) -> Row? {
    let changes = changes(now)
    guard let oldest = changes.map(\.at).min() else { return nil }
    let words = PlanPageWords()
    return Row(
      "so-far", words.soFar,
      detail: words.changes(changes.count, since: Format.month(oldest, in: now.calendar)))
  }

  /// The newest change they said yes to in the last week, and the page about it. One they made by
  /// hand isn't being tried, and neither is a line that has gone since.
  public static func thisWeek(_ now: Snapshot) -> (value: Phrase, opens: PageID)? {
    guard let plan = now.plan,
      let from = now.calendar.date(byAdding: .day, value: -days, to: now.now)
    else { return nil }
    let words = PlanPageWords()
    let recent = now.planHistory.filter { $0.at > from && $0.at <= now.now }
    for event in recent.sorted(by: { $0.at > $1.at }) where event.why != .theyChose {
      switch event.what {
      case .changed(let change):
        guard !change.isTonightOnly,
          let said = words.changed(change, in: now.calendar)
        else { continue }
        if case .steadyMornings = change { return (said, .why(.unlock)) }
        return (said, .why(.lock))
      case .added(let kind) where plan.line(kind) != nil:
        return (now.name(of: kind, words), .why(kind))
      default: continue
      }
    }
    return nil
  }
}
