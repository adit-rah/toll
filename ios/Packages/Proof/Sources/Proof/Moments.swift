import Foundation
import Promises
import StandIns

/// The moments every page has to survive. Every person at the hours of a day that differ, every state
/// a lock can be in, a new phone, and one hour over two weeks. Moments that behave alike are left out,
/// so that walking every feature stays quick.
public enum Moments {
  /// Every moment, apart from the two weeks in `nights`.
  public static let all: [Snapshot] = named.map(\.now)

  /// The same night hour on one night after another, for what moves between nights.
  public static let nights: [Snapshot] = (0..<Numbers.nightsCompared).map { n in
    let person = People.losesTrack
    let night = Night(year: 2026, month: 12, day: 1).adding(n, in: person.calendar)
    return .standIn(person, at: .init(2, 30), night: night)
  }

  /// One person through a day, in every state at night, and on a new phone.
  public static func of(_ person: Person) -> [Snapshot] {
    (day(person) + states(person) + newPhone(person)).map(\.now)
  }

  static let named: [Pages.Moment] =
    People.all.flatMap(day)
    + [People.losesTrack, People.insomnia].flatMap { states($0) + newPhone($0) }
    + People.all.map { moment($0, 1, 14, .locked(Locked(since: at($0).addingTimeInterval(-600)))) }
    + People.all.flatMap(careful)
    + People.all.map(unanswered)

  /// Before the health question is answered, when less may be offered than after a clear no.
  private static func unanswered(_ person: Person) -> Pages.Moment {
    let made = moment(person, 18, 20)
    var now = made.now
    now.facts[.healthAnswer] = Fact(.notAsked, source: .told, asOf: now.now)
    return Pages.Moment("health-unanswered, \(made.name)", now)
  }

  /// After yes, unsure or skip, which a page can't tell apart: an evening and a night.
  private static func careful(_ person: Person) -> [Pages.Moment] {
    var person = person
    person.situation.insert(.healthCaution)
    let locked = LockState.locked(Locked(since: at(person).addingTimeInterval(-600)))
    return [moment(person, 18, 20), moment(person, 1, 14, locked)].map {
      Pages.Moment("health-yes, \($0.name)", $0.now)
    }
  }

  private static func day(_ person: Person) -> [Pages.Moment] {
    [(7, 5), (12, 0), (18, 20), (21, 45)].map { moment(person, $0.0, $0.1) }
  }

  private static func at(_ person: Person) -> Date {
    Snapshot.standIn(person, at: TimeOfDay(1, 14)).now
  }

  private static func moment(
    _ person: Person, _ hour: Int, _ minute: Int, _ state: LockState? = nil
  ) -> Pages.Moment {
    let now = Snapshot.standIn(person, at: TimeOfDay(hour, minute), state: state)
    let said = state.map { ", \($0)" } ?? ""
    return Pages.Moment("\(person.id) \(hour):\(minute)\(said)", now)
  }

  private static func states(_ person: Person) -> [Pages.Moment] {
    let now = at(person)
    let then = now.addingTimeInterval(-600)
    let soon = now.addingTimeInterval(300)
    let states: [LockState] = [
      .notSetUp(.access), .notSetUp(.apps), .notSetUp(.times),
      .broken(.accessOff), .broken(.appsGone), .broken(.timersRefused), .broken(.filesUnusable),
      .open, .skipped, .paused(.ill, until: nil), .paused(.away, until: soon), .away, .due,
      .locked(Locked(since: then)), .locked(Locked(since: then, early: true, undoUntil: soon)),
      .locked(Locked(since: then, morning: true)), .overdue(since: then),
      // The lock waits a minute, so this is never longer.
      .waiting(opens: now.addingTimeInterval(38)),
      .unlocked(.fiveMinutes, locksAgain: soon), .unlocked(.urgent, locksAgain: soon),
    ]
    return states.map { moment(person, 1, 14, $0) }
  }

  /// Nothing known, nothing allowed, no window hung.
  private static func newPhone(_ person: Person) -> [Pages.Moment] {
    var bare = Snapshot.standIn(person, at: TimeOfDay(20, 0), state: .notSetUp(.access))
    bare.usual = nil
    bare.plan = nil
    bare.tonight = nil
    bare.facts = Facts()
    bare.friends = []
    bare.myLook = nil
    var refused = bare
    for question in SystemQuestion.allCases { refused.allowed[question] = false }
    return [
      Pages.Moment("\(person.id), a new phone", bare),
      Pages.Moment("\(person.id), everything refused", refused),
    ]
  }
}
