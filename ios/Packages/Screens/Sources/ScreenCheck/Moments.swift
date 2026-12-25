import Foundation
import Promises
import StandIns

/// The moments every page has to survive: each made-up person, at the hours that differ, in every
/// state a lock can be in.
public enum Moments {
  public static let all: [Snapshot] = People.all.flatMap { of($0) }

  public static func of(_ person: Person) -> [Snapshot] {
    let open = [
      TimeOfDay(7, 5), TimeOfDay(12, 0), TimeOfDay(18, 20), TimeOfDay(21, 45),
    ].map { Snapshot.standIn(person, at: $0) }
    let at = Snapshot.standIn(person, at: TimeOfDay(1, 14)).now
    let night = states(at).map { Snapshot.standIn(person, at: TimeOfDay(1, 14), state: $0) }
    // A new phone: nothing known, nothing allowed, no window hung.
    var bare = Snapshot.standIn(person, at: TimeOfDay(20, 0), state: .notSetUp(.access))
    bare.usual = nil
    bare.plan = nil
    bare.tonight = nil
    bare.facts = Facts()
    bare.friends = []
    bare.myLook = nil
    var refused = bare
    for question in SystemQuestion.allCases { refused.allowed[question] = false }
    return open + night + [bare, refused]
  }

  private static func states(_ now: Date) -> [LockState] {
    let then = now.addingTimeInterval(-600)
    let soon = now.addingTimeInterval(300)
    return [
      .notSetUp(.access), .notSetUp(.apps), .notSetUp(.times),
      .broken(.accessOff), .broken(.appsGone), .broken(.timersRefused), .broken(.filesUnusable),
      .open, .skipped, .paused(.ill, until: nil), .paused(.away, until: soon), .away, .due,
      .locked(Locked(since: then)), .locked(Locked(since: then, early: true, undoUntil: soon)),
      .locked(Locked(since: then, morning: true)), .overdue(since: then), .waiting(opens: soon),
      .unlocked(.fiveMinutes, locksAgain: soon), .unlocked(.urgent, locksAgain: soon),
    ]
  }
}
